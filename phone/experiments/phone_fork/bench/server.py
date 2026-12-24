"""Offline synthetic Chrome mobile benchmark. No request or device logging."""
import argparse
import datetime
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import math
from pathlib import Path
import re
import secrets
import threading
from urllib.parse import urlsplit

HOME = Path(__file__).resolve().parent
PAGE = (HOME / "bench.html").read_bytes()
REV = hashlib.sha256(PAGE).hexdigest()[:12]
TAG = r"[A-Za-z0-9][A-Za-z0-9_-]{0,39}"
mutex = threading.Lock()
pending, seq = {}, {}
mark = "test"


def now():
    return datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="milliseconds")


def alloc(tag):
    with mutex:
        tag = tag or mark
        if tag not in seq:
            seq[tag] = max((int(p.stem.split("-")[-1]) for p in folder.glob(tag + "-*.json")
                            if re.fullmatch(re.escape(tag) + r"-\d+", p.stem)), default=0)
        seq[tag] += 1
        name = f"{tag}-{seq[tag]:04d}"
        key = secrets.token_hex(16)
        if len(pending) >= 128:
            pending.pop(next(iter(pending)))
        pending[key] = (name, now())
        print("START", name, flush=True)
        return {"id": name, "key": key}


def number(x):
    if type(x) not in (int,float) or not (0 <= x <= 10000000):
        raise ValueError()
    return round(x,3)


def percentile(a,q):
    return a[max(0,math.ceil(len(a)*q)-1)] if a else None


def summarize(raw):
    required = ('width height dpr dom_build_start_ms layout_end_ms first_raf_ms '
                'scroll_start_ms scroll_end_ms elapsed_ms extent_px peak_px').split()
    nullable = 'first_paint_ms fcp_ms response_start_ms response_end_ms'.split()
    flags = 'hidden changed startup_changed long_task_supported'.split()
    metrics = {k:number(raw[k]) for k in required}
    for k in nullable:
        metrics[k] = None if raw[k] is None else number(raw[k])
    for k in flags:
        if type(raw[k]) is not bool:
            raise ValueError()
        metrics[k] = raw[k]
    samples = {}
    for k in ('warm_ms','frames_ms','long_tasks_ms'):
        if not isinstance(raw[k],list) or len(raw[k])>4000:
            raise ValueError()
        samples[k]=[number(x) for x in raw[k]]
    frames = sorted(samples['frames_ms'])
    warm = sorted(samples['warm_ms'])
    duration = metrics['scroll_end_ms']-metrics['scroll_start_ms']
    if duration <= 0 or not frames:
        raise ValueError()
    issues=[]
    if metrics['hidden']: issues.append("hidden")
    if metrics['changed']: issues.append("resized")
    if metrics['fcp_ms'] is None: issues.append("no_fcp")
    if metrics['peak_px']<14000: issues.append("short_scroll")
    if abs(sum(frames)-duration)>2 or duration<7995 or duration>9000: issues.append("timing")
    if len(warm)<8: issues.append("warmup")
    metrics.update(
        valid=not issues, issues=issues, fps=round(1000*len(frames)/duration,2),
        scroll_ms=round(duration,3), frames=len(frames),
        dom_layout_ms=round(metrics["layout_end_ms"]-metrics["dom_build_start_ms"],3),
        warm_p50_ms=percentile(warm,.50), p50_ms=percentile(frames,.5),
        p95_ms=percentile(frames,.95), p99_ms=percentile(frames,.99), max_ms=frames[-1],
        over25=sum(x>25 for x in frames), over33_5=sum(x>33.5 for x in frames),
        over50=sum(x>50 for x in frames), long_tasks=len(samples['long_tasks_ms']),
        long_task_ms=round(sum(samples['long_tasks_ms']),3),
    )
    return metrics,samples


def save(key,raw):
    stats,samples = summarize(raw)
    with mutex:
        name,stamp = pending.pop(key)
        document = dict(run=name, revision=REV, started=stamp, finished=now(), **stats, **samples)
        path = folder / (name+".json")
        tmp = path.with_suffix(".tmp")
        tmp.write_text(json.dumps(document,ensure_ascii=True,allow_nan=False)+"\n")
        tmp.replace(path)
        print("SAVED",name, json.dumps(stats),flush=True)
        return stats


class Handler(BaseHTTPRequestHandler):
    def log_message(self,*args): pass

    def reply(self,code=200,data=None):
        html = isinstance(data,bytes)
        body = data if html else json.dumps(data).encode()
        self.send_response(code)
        self.send_header('Content-Type', ('text/html' if html else 'application/json')+'; charset=utf-8')
        self.send_header('Content-Length',str(len(body)))
        self.send_header('Cache-Control','no-store, max-age=0')
        self.send_header('Referrer-Policy','no-referrer')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Content-Security-Policy',"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; connect-src 'self'; frame-ancestors 'none'")
        self.end_headers()
        if self.command!='HEAD': self.wfile.write(body)

    def do_HEAD(self):
        self.reply()

    def do_GET(self):
        path = urlsplit(self.path).path
        if path=='/health':
            return self.reply(data={'ready':True,'revision':REV,'mark':mark})
        match = re.fullmatch(r'/run(?:/('+TAG+r'))?/?',path)
        if match:
            data = alloc(match.group(1))
            return self.reply(data=PAGE.replace(b'__CONFIG__',json.dumps(data).encode()))
        match = re.fullmatch(r'/latest/('+TAG+r')',path)
        if match:
            name=match.group(1)
            files=[p for p in folder.glob(name+'-*.json') if re.fullmatch(re.escape(name)+r'-\d+',p.stem)]
            if files:
                obj=json.loads(max(files,key=lambda p:int(p.stem.split('-')[-1])).read_text())
                return self.reply(data={k:v for k,v in obj.items() if k not in ('warm_ms','frames_ms','long_tasks_ms')})
        self.reply(404)

    def do_POST(self):
        global mark
        path = urlsplit(self.path).path
        if self.headers.get('Sec-Fetch-Site','same-origin')!='same-origin':
            return self.reply(403)
        m = re.fullmatch(r'/mark/('+TAG+r')',path)
        if m and 'Origin' not in self.headers:
            with mutex:
                mark = m.group(1)
            return self.reply(data={'mark':mark})
        m = re.fullmatch(r'/result/([a-f0-9]{32})',path)
        if not m or self.headers.get_content_type() != 'application/json':
            return self.reply(404)
        try:
            size=int(self.headers['Content-Length'])
            if not 0<size<=100000: raise ValueError()
            stats = save(m.group(1),json.loads(self.rfile.read(size)))
        except (ValueError, TypeError, KeyError, RecursionError, OverflowError):
            return self.reply(400)
        self.reply(data=stats)


if __name__ == '__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--port',type=int,default=18782)
    p.add_argument('--results',type=Path,default=HOME/'results')
    args=p.parse_args()
    folder=args.results.resolve()
    folder.mkdir(mode=0o700,parents=True,exist_ok=True)
    server=ThreadingHTTPServer(('127.0.0.1',args.port),Handler)
    print(f'READY http://127.0.0.1:{args.port}/run   {REV}  {folder}',flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
