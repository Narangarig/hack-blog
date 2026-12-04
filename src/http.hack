namespace Blog;

// ---------------------------------------------------------------------------
// Config
// ---------------------------------------------------------------------------

function env(string $key, string $default = ''): string {
  $value = \getenv($key);
  return ($value is string && $value !== '') ? $value : $default;
}

// ---------------------------------------------------------------------------
// Request
// ---------------------------------------------------------------------------

function superglobal(string $name): dict<arraykey, mixed> {
  $value = \HH\global_get($name);
  return $value is KeyedContainer<_, _> ? dict($value) : dict[];
}

function server_var(string $key): string {
  $value = superglobal('_SERVER')[$key] ?? '';
  return $value is string ? $value : '';
}

function method(): string {
  return \strtoupper(server_var('REQUEST_METHOD') ?: 'GET');
}

/** URL path split into decoded segments: "/post/hello" -> vec["post", "hello"]. */
function path_segments(): vec<string> {
  $path = \parse_url(server_var('REQUEST_URI'), \PHP_URL_PATH);
  $path = $path is string ? \trim($path, '/') : '';
  if ($path === '') {
    return vec[];
  }
  $segments = vec[];
  foreach (\explode('/', $path) as $segment) {
    $segments[] = \rawurldecode($segment);
  }
  return $segments;
}

/** A POST field as a trimmed string ('' when missing). */
function input(string $key): string {
  $value = superglobal('_POST')[$key] ?? '';
  return $value is string ? \trim($value) : '';
}

function cookie(string $key): string {
  $value = superglobal('_COOKIE')[$key] ?? '';
  return $value is string ? $value : '';
}

// ---------------------------------------------------------------------------
// Response
// ---------------------------------------------------------------------------

function send_html(string $body, int $status = 200): void {
  \http_response_code($status);
  \header('Content-Type: text/html; charset=utf-8');
  echo $body;
}

/** Redirect after a POST so a browser refresh doesn't resubmit the form. */
function redirect(string $location): void {
  \http_response_code(303);
  \header('Location: '.$location);
}

/** Escape text for safe use inside HTML content and attribute values. */
function e(?string $text): string {
  return \htmlspecialchars($text ?? '', \ENT_QUOTES | \ENT_SUBSTITUTE, 'UTF-8');
}

function url_segment(string $value): string {
  return \rawurlencode($value);
}

function str_length(string $text): int {
  return \mb_strlen($text, 'UTF-8');
}
