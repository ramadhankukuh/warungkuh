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

  // Ambil profil dasar; bila field email tidak diizinkan (App Mode Live tanpa
  // Advanced Access), Graph API cukup mengembalikan id + name.
  const ambilMe = async (fields: string) => {
    const res = await fetch(
      `https://graph.facebook.com/me?fields=${fields}&access_token=${encodeURIComponent(accessToken)}`,
    );
    if (!res.ok) return null;
    return (await res.json()) as Partial<FacebookProfile>;
  };
  const me = (await ambilMe('id,name,email')) ?? (await ambilMe('id,name'));
  if (!me?.id) return null;
  return { id: me.id, name: me.name, email: me.email };
}
