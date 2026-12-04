namespace Blog;

type Row = dict<string, ?string>;

/** One MySQL connection per request, opened on first use. */
final class DB {
  private static ?\AsyncMysqlConnection $conn = null;

  public static async function get(): Awaitable<\AsyncMysqlConnection> {
    $conn = self::$conn;
    if ($conn is null) {
      $conn = await \AsyncMysqlClient::connect(
        env('DB_HOST', 'mysql'),
        (int)env('DB_PORT', '3306'),
        env('DB_NAME', 'blog'),
        env('DB_USER', 'blog'),
        env('DB_PASSWORD'),
      );
      await $conn->query('SET NAMES utf8mb4');
      self::$conn = $conn;
    }
    return $conn;
  }
}

function rows(\AsyncMysqlQueryResult $result): vec<Row> {
  $rows = vec[];
  foreach ($result->mapRows() as $row) {
    $rows[] = dict($row);
  }
  return $rows;
}

function first_row(\AsyncMysqlQueryResult $result): ?Row {
  $rows = rows($result);
  return $rows ? $rows[0] : null;
}

// ---------------------------------------------------------------------------
// Posts
// ---------------------------------------------------------------------------

async function list_posts(): Awaitable<vec<Row>> {
  $db = await DB::get();
  $result = await $db->query(
    'SELECT p.id, p.title, p.slug, p.body, p.created_at,
            (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS comment_count
       FROM posts p
      ORDER BY p.created_at DESC, p.id DESC',
  );
  return rows($result);
}

async function find_post_by_slug(string $slug): Awaitable<?Row> {
  $db = await DB::get();
  $result = await $db->queryf(
    'SELECT id, title, slug, body, created_at, updated_at FROM posts WHERE slug = %s',
    $slug,
  );
  return first_row($result);
}

async function find_post(int $id): Awaitable<?Row> {
  $db = await DB::get();
  $result = await $db->queryf(
    'SELECT id, title, slug, body, created_at, updated_at FROM posts WHERE id = %d',
    $id,
  );
  return first_row($result);
}

/** Creates a post and returns its slug. */
async function create_post(string $title, string $body): Awaitable<string> {
  $slug = await unique_slug(slugify($title));
  $db = await DB::get();
  await $db->queryf(
    'INSERT INTO posts (title, slug, body) VALUES (%s, %s, %s)',
    $title,
    $slug,
    $body,
  );
  return $slug;
}

/** The slug is kept as-is so existing links keep working. */
async function update_post(int $id, string $title, string $body): Awaitable<void> {
  $db = await DB::get();
  await $db->queryf(
    'UPDATE posts SET title = %s, body = %s WHERE id = %d',
    $title,
    $body,
    $id,
  );
}

/** Comments are removed by the ON DELETE CASCADE foreign key. */
async function delete_post(int $id): Awaitable<void> {
  $db = await DB::get();
  await $db->queryf('DELETE FROM posts WHERE id = %d', $id);
}

function slugify(string $title): string {
  // Transliterate accents (é -> e) where possible, then keep [a-z0-9-].
  // iconv only transliterates under a UTF-8 locale; in "C" it emits "?".
  \setlocale(\LC_CTYPE, 'C.UTF-8');
  $ascii = \iconv('UTF-8', 'ASCII//TRANSLIT//IGNORE', $title);
  $slug = \strtolower($ascii is string ? $ascii : $title);
  $slug = (string)\preg_replace('/[^a-z0-9]+/', '-', $slug);
  $slug = \substr(\trim($slug, '-'), 0, 200);
  return \rtrim($slug, '-') ?: 'post';
}

async function unique_slug(string $base): Awaitable<string> {
  $db = await DB::get();
  $slug = $base;
  for ($n = 2; ; $n++) {
    $result = await $db->queryf('SELECT 1 FROM posts WHERE slug = %s', $slug);
    if ($result->numRows() === 0) {
      return $slug;
    }
    $slug = $base.'-'.$n;
  }
}

// ---------------------------------------------------------------------------
// Comments
// ---------------------------------------------------------------------------

async function list_comments(int $post_id): Awaitable<vec<Row>> {
  $db = await DB::get();
  $result = await $db->queryf(
    'SELECT id, author, body, created_at FROM comments
      WHERE post_id = %d ORDER BY created_at, id',
    $post_id,
  );
  return rows($result);
}

async function add_comment(int $post_id, string $author, string $body): Awaitable<void> {
  $db = await DB::get();
  await $db->queryf(
    'INSERT INTO comments (post_id, author, body) VALUES (%d, %s, %s)',
    $post_id,
    $author,
    $body,
  );
}

/** Deletes a comment and returns the slug of its post (null if not found). */
async function delete_comment(int $id): Awaitable<?string> {
  $db = await DB::get();
  $post = first_row(await $db->queryf(
    'SELECT p.slug FROM comments c JOIN posts p ON p.id = c.post_id WHERE c.id = %d',
    $id,
  ));
  if ($post is null) {
    return null;
  }
  await $db->queryf('DELETE FROM comments WHERE id = %d', $id);
  return $post['slug'];
}
