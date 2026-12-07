import type { HvigorPlugin } from '@ohos/hvigor';
import { hapTasks, OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { copyFileSync, existsSync, mkdirSync, renameSync, rmSync } from 'fs';
import { join } from 'path';

const desktopHaps: HvigorPlugin = {
    pluginId: 'chromium-desktop-haps',
    apply(node) {
        node.afterNodeEvaluate(() => {
            const context: OhosHapContext = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN);
            node.getTaskByName('assembleHap')?.afterRun(() => {
                context.targets(target => {
                    if (target.getTargetName() !== 'default') return;
                    const output = join(context.getModulePath(), '..', 'outputs');
                    mkdirSync(output, { recursive: true });
                    for (const kind of ['unsigned', 'signed']) {
                        const source = join(target.getBuildTargetOutputPath(), `chromium-default-${kind}.hap`);
                        const dest = join(output, `Chromium_desktop_${kind}.hap`);
                        if (kind === 'signed' && !existsSync(source)) {
                            rmSync(dest, { force: true });
                            continue;
                        }
                        const temp = `${dest}.${process.pid}.tmp`;
                        try {
                            copyFileSync(source, temp);
                            renameSync(temp, dest);
                        } finally {
                            rmSync(temp, { force: true });
                        }
                    }
                });
            });
        });
    }
};

export default {
    system: hapTasks,
    plugins: [desktopHaps]
}
