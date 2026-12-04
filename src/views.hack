namespace Blog;

// All user-provided text goes through e() before it reaches the HTML.

function layout(string $title, string $content): string {
  $site = e(env('BLOG_TITLE', 'Hack Blog'));
  $nav = is_admin()
    ? '<a href="/admin/posts/new" class="button">New post</a>'.
      '<form method="post" action="/admin/logout" class="inline">'.csrf_field().
      '<button type="submit" class="link">Log out</button></form>'
    : '<a href="/admin/login">Admin</a>';
  $page_title = $title === '' ? $site : e($title).' · '.$site;

  return '<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>'.$page_title.'</title>
  <link rel="stylesheet" href="/style.css">
</head>
<body>
  <header class="site-header">
    <div class="wrap">
      <a href="/" class="brand">'.$site.'</a>
      <nav>'.$nav.'</nav>
    </div>
  </header>
  <main class="wrap">'.$content.'</main>
  <footer class="wrap site-footer">Built with Hack, HHVM &amp; MySQL</footer>
</body>
</html>';
}

function csrf_field(): string {
  return '<input type="hidden" name="_csrf" value="'.e(csrf_token()).'">';
}

function format_date(?string $datetime): string {
  $ts = \strtotime($datetime ?? '');
  return $ts === false ? '' : \date('F j, Y', $ts);
}

/** Plain text -> paragraphs (blank line separated) with line breaks kept. */
function render_body(?string $text): string {
  $text = \trim(\str_replace("\r\n", "\n", $text ?? ''));
  $html = '';
  foreach (\explode("\n\n", $text) as $paragraph) {
    $paragraph = \trim($paragraph);
    if ($paragraph !== '') {
      $html .= '<p>'.\nl2br(e($paragraph)).'</p>';
    }
  }
  return $html;
}

function excerpt(?string $text, int $length = 220): string {
  $text = \trim((string)\preg_replace('/\s+/u', ' ', $text ?? ''));
  return str_length($text) > $length
    ? \rtrim(\mb_substr($text, 0, $length, 'UTF-8')).'…'
    : $text;
}

function plural(int $n, string $word): string {
  return $n.' '.$word.($n === 1 ? '' : 's');
}

function error_list(vec<string> $errors): string {
  if (!$errors) {
    return '';
  }
  $items = '';
  foreach ($errors as $error) {
    $items .= '<li>'.e($error).'</li>';
  }
  return '<ul class="errors">'.$items.'</ul>';
}

// ---------------------------------------------------------------------------
// Pages
// ---------------------------------------------------------------------------

function home_page(vec<Row> $posts): string {
  if (!$posts) {
    $empty = is_admin()
      ? '<a href="/admin/posts/new">Write the first one</a>.'
      : 'Check back soon.';
    return layout('', '<p class="empty">No posts yet. '.$empty.'</p>');
  }
  $items = '';
  foreach ($posts as $post) {
    $url = '/post/'.url_segment($post['slug'] ?? '');
    $items .= '<article class="post-summary">
      <h2><a href="'.e($url).'">'.e($post['title']).'</a></h2>
      <p class="meta">'.e(format_date($post['created_at'])).' · '.
        e(plural((int)$post['comment_count'], 'comment')).'</p>
      <p>'.e(excerpt($post['body'])).'</p>
      <a href="'.e($url).'" class="more">Read more →</a>
    </article>';
  }
  return layout('', $items);
}

function post_page(
  Row $post,
  vec<Row> $comments,
  vec<string> $errors = vec[],
  dict<string, string> $old = dict[],
): string {
  $slug = $post['slug'] ?? '';
  $admin = is_admin();

  $admin_tools = '';
  if ($admin) {
    $id = (string)$post['id'];
    $admin_tools = '<div class="admin-tools">
      <a href="/admin/posts/'.e($id).'/edit" class="button secondary">Edit</a>
      <form method="post" action="/admin/posts/'.e($id).'/delete" class="inline"
            onsubmit="return confirm(\'Delete this post and its comments?\')">'.
        csrf_field().'<button type="submit" class="button danger">Delete</button>
      </form>
    </div>';
  }

  $comment_html = '';
  foreach ($comments as $comment) {
    $delete = $admin
      ? '<form method="post" action="/admin/comments/'.e($comment['id']).'/delete" class="inline">'.
        csrf_field().'<button type="submit" class="link danger">Delete</button></form>'
      : '';
    $comment_html .= '<li class="comment">
      <p class="meta"><strong>'.e($comment['author']).'</strong> · '.
        e(format_date($comment['created_at'])).' '.$delete.'</p>
      '.render_body($comment['body']).'
    </li>';
  }
  if ($comment_html === '') {
    $comment_html = '<li class="empty">No comments yet. Be the first!</li>';
  }

  $content = '<article class="post">
    <h1>'.e($post['title']).'</h1>
    <p class="meta">'.e(format_date($post['created_at'])).'</p>
    '.$admin_tools.'
    <div class="post-body">'.render_body($post['body']).'</div>
  </article>
  <section class="comments" id="comments">
    <h2>'.e(plural(\count($comments), 'comment')).'</h2>
    <ul>'.$comment_html.'</ul>
    <form method="post" action="/post/'.e(url_segment($slug)).'/comments#comments" class="card">
      <h3>Leave a comment</h3>
      '.error_list($errors).'
      <label>Name <input name="author" maxlength="80" required value="'.e($old['author'] ?? '').'"></label>
      <label>Comment <textarea name="body" rows="4" maxlength="2000" required>'.e($old['body'] ?? '').'</textarea></label>
      <button type="submit" class="button">Post comment</button>
    </form>
  </section>';

  return layout($post['title'] ?? '', $content);
}

function post_form_page(
  string $heading,
  string $action,
  string $title,
  string $body,
  vec<string> $errors = vec[],
): string {
  $content = '<h1>'.e($heading).'</h1>
  <form method="post" action="'.e($action).'" class="card">
    '.csrf_field().error_list($errors).'
    <label>Title <input name="title" maxlength="200" required value="'.e($title).'"></label>
    <label>Body <textarea name="body" rows="16" required>'.e($body).'</textarea></label>
    <p class="hint">Separate paragraphs with a blank line.</p>
    <button type="submit" class="button">Save</button>
    <a href="/" class="cancel">Cancel</a>
  </form>';
  return layout($heading, $content);
}

function login_page(string $error = ''): string {
  $notice = auth_configured()
    ? ''
    : '<p class="errors">Admin login is disabled: set ADMIN_PASSWORD and APP_SECRET.</p>';
  $content = '<h1>Admin login</h1>
  <form method="post" action="/admin/login" class="card narrow">
    '.$notice.($error === '' ? '' : error_list(vec[$error])).'
    <label>Password <input type="password" name="password" required autofocus></label>
    <button type="submit" class="button">Log in</button>
  </form>';
  return layout('Admin login', $content);
}

function message_page(string $title, string $message): string {
  return layout($title, '<h1>'.e($title).'</h1><p>'.e($message).'</p><p><a href="/">← Back to all posts</a></p>');
}
