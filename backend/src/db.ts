import { createClient, type Client } from '@libsql/client/web';

export interface EnvBindings {
  TURSO_DATABASE_URL: string;
  TURSO_AUTH_TOKEN: string;
  JWT_SECRET: string;
  GOOGLE_CLIENT_ID?: string;    // client Web (audience ID token)
  FACEBOOK_APP_ID?: string;
  FACEBOOK_APP_SECRET?: string;
  RAJAONGKIR_API_KEY?: string;
  RAJAONGKIR_BASE_URL?: string;
  ORIGIN_DESTINATION_ID?: string;
  MIDTRANS_SERVER_KEY?: string;
  MIDTRANS_CLIENT_KEY?: string;
  MIDTRANS_IS_PRODUCTION?: string;
}

export function getDb(env: EnvBindings): Client {
  return createClient({
    url: env.TURSO_DATABASE_URL,
    authToken: env.TURSO_AUTH_TOKEN,
  });
}
