// Front controller. nginx sends every request that isn't a static file here;
// visitors never see this file in the URL. The app lives in ../src, outside
// the web root, so none of it can be requested directly.

<<__EntryPoint>>
async function main(): Awaitable<void> {
  require_once __DIR__.'/../src/http.hack';
  require_once __DIR__.'/../src/db.hack';
  require_once __DIR__.'/../src/auth.hack';
  require_once __DIR__.'/../src/views.hack';
  require_once __DIR__.'/../src/app.hack';

  await \Blog\handle_request();
}
