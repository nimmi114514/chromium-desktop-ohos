export interface PhoneDoodle {
  light?: string;
  dark?: string;
  title?: string;
  url?: string;
  animated?: string;
  darkAnimated?: string;
  expires?: number;
}

export interface DoodleReply extends PhoneDoodle {
  request: number;
  status: string;
}
