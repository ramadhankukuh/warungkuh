// Validasi access token Facebook lewat Graph API debug_token (app token),
// lalu ambil profil dasar. Token klien tidak pernah dipercaya begitu saja.

export interface FacebookProfile {
  id: string;
  name?: string;
  email?: string;
}

export async function getFacebookProfile(
  accessToken: string,
  appId: string,
  appSecret: string,
): Promise<FacebookProfile | null> {
  const appToken = `${appId}|${appSecret}`;
  const debugRes = await fetch(
    `https://graph.facebook.com/debug_token?input_token=${encodeURIComponent(accessToken)}&access_token=${encodeURIComponent(appToken)}`,
  );
  if (!debugRes.ok) return null;
  const debug = (await debugRes.json()) as {
    data?: { is_valid?: boolean; app_id?: string };
  };
  if (debug.data?.is_valid !== true || debug.data.app_id !== appId) return null;

  const meRes = await fetch(
    `https://graph.facebook.com/me?fields=id,name,email&access_token=${encodeURIComponent(accessToken)}`,
  );
  if (!meRes.ok) return null;
  const me = (await meRes.json()) as Partial<FacebookProfile>;
  if (!me.id) return null;
  return { id: me.id, name: me.name, email: me.email };
}
