import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const EMPTY_SHA256 = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
const R2_REGION = 'auto';
const R2_SERVICE = 's3';

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function isValidObjectPath(path: unknown): path is string {
  if (typeof path !== 'string') return false;
  const trimmed = path.trim();
  if (!trimmed || trimmed.startsWith('/') || trimmed.includes('..') || trimmed.includes('\\')) {
    return false;
  }
  return (
    trimmed.startsWith('projects/') ||
    trimmed.startsWith('news/') ||
    trimmed.startsWith('members/') ||
    trimmed.startsWith('profiles/')
  );
}

function canUserWritePath(
  path: string,
  userId: string,
  profile: { role?: string | null; member_id?: string | null } | null,
): boolean {
  if (profile?.role === 'admin') {
    return true;
  }
  if (path === `profiles/${userId}/profile.jpg`) {
    return true;
  }
  if (profile?.member_id && path === `members/${profile.member_id}/profile.jpg`) {
    return true;
  }
  return false;
}

function encodeR2Path(bucket: string, key: string): string {
  const encodedKey = key
    .split('/')
    .map((segment) => encodeURIComponent(segment))
    .join('/');
  return `/${encodeURIComponent(bucket)}/${encodedKey}`;
}

function toHex(buffer: ArrayBuffer): string {
  return Array.from(new Uint8Array(buffer))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

async function sha256Hex(message: string): Promise<string> {
  const data = new TextEncoder().encode(message);
  const hash = await crypto.subtle.digest('SHA-256', data);
  return toHex(hash);
}

async function hmacSha256(key: ArrayBuffer | Uint8Array, message: string): Promise<ArrayBuffer> {
  const cryptoKey = await crypto.subtle.importKey(
    'raw',
    key,
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  return await crypto.subtle.sign('HMAC', cryptoKey, new TextEncoder().encode(message));
}

async function getSigningKey(
  secretAccessKey: string,
  dateStamp: string,
  region: string,
  service: string,
): Promise<ArrayBuffer> {
  const kSecret = new TextEncoder().encode(`AWS4${secretAccessKey}`);
  const kDate = await hmacSha256(kSecret, dateStamp);
  const kRegion = await hmacSha256(kDate, region);
  const kService = await hmacSha256(kRegion, service);
  return await hmacSha256(kService, 'aws4_request');
}

function formatAmzDate(now: Date): { amzDate: string; dateStamp: string } {
  const iso = now.toISOString().replace(/[:-]|\.\d{3}/g, '');
  return {
    amzDate: iso,
    dateStamp: iso.slice(0, 8),
  };
}

interface R2Config {
  accountId: string;
  accessKeyId: string;
  secretAccessKey: string;
  bucketName: string;
}

async function createPresignedUrl(
  config: R2Config,
  method: 'GET' | 'PUT',
  objectKey: string,
  expiresInSeconds: number,
): Promise<string> {
  const host = `${config.accountId}.r2.cloudflarestorage.com`;
  const canonicalUri = encodeR2Path(config.bucketName, objectKey);
  const { amzDate, dateStamp } = formatAmzDate(new Date());
  const credentialScope = `${dateStamp}/${R2_REGION}/${R2_SERVICE}/aws4_request`;

  const queryParams: [string, string][] = [
    ['X-Amz-Algorithm', 'AWS4-HMAC-SHA256'],
    ['X-Amz-Credential', `${config.accessKeyId}/${credentialScope}`],
    ['X-Amz-Date', amzDate],
    ['X-Amz-Expires', String(expiresInSeconds)],
    ['X-Amz-SignedHeaders', 'host'],
  ];
  queryParams.sort((a, b) => a[0].localeCompare(b[0]));

  const canonicalQueryString = queryParams
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
    .join('&');

  const canonicalHeaders = `host:${host}\n`;
  const canonicalRequest = [
    method,
    canonicalUri,
    canonicalQueryString,
    canonicalHeaders,
    'host',
    'UNSIGNED-PAYLOAD',
  ].join('\n');

  const stringToSign = [
    'AWS4-HMAC-SHA256',
    amzDate,
    credentialScope,
    await sha256Hex(canonicalRequest),
  ].join('\n');

  const signingKey = await getSigningKey(
    config.secretAccessKey,
    dateStamp,
    R2_REGION,
    R2_SERVICE,
  );
  const signature = toHex(await hmacSha256(signingKey, stringToSign));

  return `https://${host}${canonicalUri}?${canonicalQueryString}&X-Amz-Signature=${signature}`;
}

async function deleteR2Object(config: R2Config, objectKey: string): Promise<void> {
  const host = `${config.accountId}.r2.cloudflarestorage.com`;
  const canonicalUri = encodeR2Path(config.bucketName, objectKey);
  const { amzDate, dateStamp } = formatAmzDate(new Date());
  const credentialScope = `${dateStamp}/${R2_REGION}/${R2_SERVICE}/aws4_request`;

  const canonicalHeaders =
    `host:${host}\n` +
    `x-amz-content-sha256:${EMPTY_SHA256}\n` +
    `x-amz-date:${amzDate}\n`;
  const signedHeaders = 'host;x-amz-content-sha256;x-amz-date';

  const canonicalRequest = [
    'DELETE',
    canonicalUri,
    '',
    canonicalHeaders,
    signedHeaders,
    EMPTY_SHA256,
  ].join('\n');

  const stringToSign = [
    'AWS4-HMAC-SHA256',
    amzDate,
    credentialScope,
    await sha256Hex(canonicalRequest),
  ].join('\n');

  const signingKey = await getSigningKey(
    config.secretAccessKey,
    dateStamp,
    R2_REGION,
    R2_SERVICE,
  );
  const signature = toHex(await hmacSha256(signingKey, stringToSign));

  const authorization =
    `AWS4-HMAC-SHA256 Credential=${config.accessKeyId}/${credentialScope}, ` +
    `SignedHeaders=${signedHeaders}, Signature=${signature}`;

  const response = await fetch(`https://${host}${canonicalUri}`, {
    method: 'DELETE',
    headers: {
      Host: host,
      'x-amz-content-sha256': EMPTY_SHA256,
      'x-amz-date': amzDate,
      Authorization: authorization,
    },
  });

  if (!response.ok && response.status !== 404) {
    const body = await response.text();
    throw new Error(`R2 delete failed (${response.status}): ${body}`);
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  try {
    const authHeader = req.headers.get('Authorization');
    if (!authHeader) {
      return jsonResponse({ error: 'Missing Authorization header' }, 401);
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();
    if (authError || !user) {
      return jsonResponse({ error: 'Unauthorized' }, 401);
    }

    const r2Config: R2Config = {
      accountId: Deno.env.get('R2_ACCOUNT_ID') ?? '',
      accessKeyId: Deno.env.get('R2_ACCESS_KEY_ID') ?? '',
      secretAccessKey: Deno.env.get('R2_SECRET_ACCESS_KEY') ?? '',
      bucketName: Deno.env.get('R2_BUCKET_NAME') ?? '',
    };

    if (
      !r2Config.accountId ||
      !r2Config.accessKeyId ||
      !r2Config.secretAccessKey ||
      !r2Config.bucketName
    ) {
      return jsonResponse({ error: 'R2 storage is not configured on server' }, 500);
    }

    const payload = await req.json();
    const action = payload?.action;

    if (action === 'read_urls') {
      const rawPaths = Array.isArray(payload?.paths) ? payload.paths : [];
      const paths = rawPaths.filter(isValidObjectPath).slice(0, 100);
      const urls: Record<string, string> = {};

      for (const path of paths) {
        urls[path] = await createPresignedUrl(r2Config, 'GET', path, 3600);
      }

      return jsonResponse({ urls, expiresIn: 3600 });
    }

    // Check user role and linked member_id for write/delete actions
    const { data: profile, error: profileError } = await supabase
      .from('profile')
      .select('role, member_id')
      .eq('id', user.id)
      .is('deleted_at', null)
      .maybeSingle();

    if (profileError) {
      return jsonResponse({ error: 'Failed to verify user permissions' }, 403);
    }

    if (action === 'upload_url') {
      const path = payload?.path;
      if (!isValidObjectPath(path)) {
        return jsonResponse({ error: 'Invalid object path' }, 400);
      }
      if (!canUserWritePath(path, user.id, profile)) {
        return jsonResponse({ error: 'Admin permission required' }, 403);
      }

      const uploadUrl = await createPresignedUrl(r2Config, 'PUT', path, 300);
      return jsonResponse({ uploadUrl, path, expiresIn: 300 });
    }

    if (action === 'delete') {
      const rawPaths = Array.isArray(payload?.paths) ? payload.paths : [];
      const paths = rawPaths.filter(isValidObjectPath).slice(0, 100);
      if (paths.some((p) => !canUserWritePath(p, user.id, profile))) {
        return jsonResponse({ error: 'Admin permission required' }, 403);
      }
      const deleted: string[] = [];

      for (const path of paths) {
        await deleteR2Object(r2Config, path);
        deleted.push(path);
      }

      return jsonResponse({ deleted });
    }

    return jsonResponse({ error: 'Unsupported action' }, 400);
  } catch (err) {
    const message = err instanceof Error ? err.message : 'Unexpected server error';
    return jsonResponse({ error: message }, 500);
  }
});
