namespace Blog;

// Single-admin auth: the password comes from ADMIN_PASSWORD, and the login
// cookie is "<expiry>.<HMAC>" signed with APP_SECRET, so no session storage
// is needed. Admin forms carry a CSRF token derived from that cookie.

const string ADMIN_COOKIE = 'blog_admin';
const int ADMIN_SESSION_SECONDS = 7 * 24 * 3600;

function auth_configured(): bool {
  return env('ADMIN_PASSWORD') !== '' && env('APP_SECRET') !== '';
}

function sign(string $data): string {
  return \hash_hmac('sha256', $data, env('APP_SECRET'));
}

function is_admin(): bool {
  if (!auth_configured()) {
    return false;
  }
  $parts = \explode('.', cookie(ADMIN_COOKIE), 2);
  if (\count($parts) !== 2) {
    return false;
  }
  $expires = $parts[0];
  return \ctype_digit($expires)
    && (int)$expires > \time()
    && \hash_equals(sign('admin|'.$expires), $parts[1]);
}

function check_password(string $password): bool {
  return auth_configured() && \hash_equals(env('ADMIN_PASSWORD'), $password);
}

function log_in(): void {
  $expires = (string)(\time() + ADMIN_SESSION_SECONDS);
  set_admin_cookie($expires.'.'.sign('admin|'.$expires), ADMIN_SESSION_SECONDS);
}

function log_out(): void {
  set_admin_cookie('', 0);
}

function set_admin_cookie(string $value, int $max_age): void {
  \header(
    'Set-Cookie: '.ADMIN_COOKIE.'='.$value.'; Path=/; Max-Age='.$max_age.
    '; HttpOnly; SameSite=Lax',
    false,
  );
}

function csrf_token(): string {
  return sign('csrf|'.cookie(ADMIN_COOKIE));
}

/** True when the request comes from a logged-in admin through one of our forms. */
function admin_request_ok(): bool {
  return is_admin() && \hash_equals(csrf_token(), input('_csrf'));
}
