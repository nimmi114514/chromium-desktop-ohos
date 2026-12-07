export interface PhoneDoodle {
  light?: string;
  dark?: string;
  title?: string;
  url?: string;
  expires?: number;
}

export interface DoodleReply extends PhoneDoodle {
  request: number;
  status: string;
}
