namespace Blog;

// Routes:
//   GET  /                              list of posts
//   GET  /post/{slug}                   a post with its comments
//   POST /post/{slug}/comments          add a comment
//   GET  /admin/login, POST /admin/login, POST /admin/logout
//   GET  /admin/posts/new, POST /admin/posts/new
//   GET  /admin/posts/{id}/edit, POST /admin/posts/{id}/edit
//   POST /admin/posts/{id}/delete
//   POST /admin/comments/{id}/delete

async function handle_request(): Awaitable<void> {
  try {
    await route(method(), path_segments());
  } catch (\Throwable $e) {
    \error_log('Blog error: '.\get_class($e).': '.$e->getMessage()."\n".$e->getTraceAsString());
    send_html(message_page('Something went wrong', 'Please try again in a moment.'), 500);
  }
}

async function route(string $method, vec<string> $s): Awaitable<void> {
  $n = \count($s);
  $get = $method === 'GET' || $method === 'HEAD';
  $post = $method === 'POST';

  if ($n === 0 && $get) {
    send_html(home_page(await list_posts()));
    return;
  }

  if ($n >= 2 && $s[0] === 'post') {
    if ($n === 2 && $get) {
      await show_post($s[1]);
      return;
    }
    if ($n === 3 && $s[2] === 'comments' && $post) {
      await create_comment($s[1]);
      return;
    }
  }

  if ($n >= 2 && $s[0] === 'admin') {
    await route_admin($method, $s);
    return;
  }

  not_found();
}

async function route_admin(string $method, vec<string> $s): Awaitable<void> {
  $n = \count($s);
  $get = $method === 'GET' || $method === 'HEAD';
  $post = $method === 'POST';

  if ($n === 2 && $s[1] === 'login') {
    if ($get) {
      if (is_admin()) {
        redirect('/');
      } else {
        send_html(login_page());
      }
      return;
    }
    if ($post) {
      if (check_password(input('password'))) {
        log_in();
        redirect('/');
      } else {
        send_html(login_page('Wrong password.'), 401);
      }
      return;
    }
  }

  if ($n === 2 && $s[1] === 'logout' && $post) {
    if (admin_request_ok()) {
      log_out();
    }
    redirect('/');
    return;
  }

  // Everything below requires a logged-in admin.
  if (!is_admin()) {
    redirect('/admin/login');
    return;
  }
  if ($post && !admin_request_ok()) {
    send_html(message_page('Invalid form', 'Your session may have expired. Go back, reload and try again.'), 400);
    return;
  }

  if ($n === 3 && $s[1] === 'posts' && $s[2] === 'new') {
    if ($get) {
      send_html(post_form_page('New post', '/admin/posts/new', '', ''));
      return;
    }
    if ($post) {
      await save_new_post();
      return;
    }
  }

  if ($n === 4 && $s[1] === 'posts' && \ctype_digit($s[2])) {
    $id = (int)$s[2];
    if ($s[3] === 'edit' && $get) {
      await edit_post_form($id);
      return;
    }
    if ($s[3] === 'edit' && $post) {
      await save_edited_post($id);
      return;
    }
    if ($s[3] === 'delete' && $post) {
      await delete_post($id);
      redirect('/');
      return;
    }
  }

  if ($n === 4 && $s[1] === 'comments' && \ctype_digit($s[2]) && $s[3] === 'delete' && $post) {
    $slug = await delete_comment((int)$s[2]);
    redirect($slug is null ? '/' : '/post/'.url_segment($slug).'#comments');
    return;
  }

  not_found();
}

function not_found(): void {
  send_html(message_page('Page not found', 'That page doesn’t exist.'), 404);
}

// ---------------------------------------------------------------------------
// Handlers
// ---------------------------------------------------------------------------

async function show_post(string $slug): Awaitable<void> {
  $post = await find_post_by_slug($slug);
  if ($post is null) {
    not_found();
    return;
  }
  $comments = await list_comments((int)$post['id']);
  send_html(post_page($post, $comments));
}

async function create_comment(string $slug): Awaitable<void> {
  $post = await find_post_by_slug($slug);
  if ($post is null) {
    not_found();
    return;
  }
  $author = input('author');
  $body = input('body');

  $errors = vec[];
  if ($author === '' || str_length($author) > 80) {
    $errors[] = 'Name is required (up to 80 characters).';
  }
  if ($body === '' || str_length($body) > 2000) {
    $errors[] = 'Comment is required (up to 2000 characters).';
  }
  if ($errors) {
    $comments = await list_comments((int)$post['id']);
    send_html(post_page($post, $comments, $errors, dict['author' => $author, 'body' => $body]), 422);
    return;
  }

  await add_comment((int)$post['id'], $author, $body);
  redirect('/post/'.url_segment($slug).'#comments');
}

function validate_post(string $title, string $body): vec<string> {
  $errors = vec[];
  if ($title === '' || str_length($title) > 200) {
    $errors[] = 'Title is required (up to 200 characters).';
  }
  if ($body === '') {
    $errors[] = 'Body is required.';
  }
  return $errors;
}

async function save_new_post(): Awaitable<void> {
  $title = input('title');
  $body = input('body');
  $errors = validate_post($title, $body);
  if ($errors) {
    send_html(post_form_page('New post', '/admin/posts/new', $title, $body, $errors), 422);
    return;
  }
  $slug = await create_post($title, $body);
  redirect('/post/'.url_segment($slug));
}

async function edit_post_form(int $id): Awaitable<void> {
  $post = await find_post($id);
  if ($post is null) {
    not_found();
    return;
  }
  send_html(post_form_page(
    'Edit post',
    '/admin/posts/'.$id.'/edit',
    $post['title'] ?? '',
    $post['body'] ?? '',
  ));
}

async function save_edited_post(int $id): Awaitable<void> {
  $post = await find_post($id);
  if ($post is null) {
    not_found();
    return;
  }
  $title = input('title');
  $body = input('body');
  $errors = validate_post($title, $body);
  if ($errors) {
    send_html(post_form_page('Edit post', '/admin/posts/'.$id.'/edit', $title, $body, $errors), 422);
    return;
  }
  await update_post($id, $title, $body);
  redirect('/post/'.url_segment($post['slug'] ?? ''));
}
