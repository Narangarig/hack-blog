-- Runs once, the first time the MySQL data volume is created.
-- To re-run it: docker compose down -v && docker compose up -d

SET NAMES utf8mb4;

CREATE TABLE posts (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  title      VARCHAR(200) NOT NULL,
  slug       VARCHAR(220) NOT NULL,
  body       MEDIUMTEXT   NOT NULL,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uniq_slug (slug),
  KEY idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE comments (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  post_id    INT UNSIGNED NOT NULL,
  author     VARCHAR(80)  NOT NULL,
  body       TEXT         NOT NULL,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_post (post_id, created_at),
  CONSTRAINT fk_comments_post FOREIGN KEY (post_id) REFERENCES posts (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO posts (title, slug, body) VALUES
('Hello, world', 'hello-world',
 'This is the first post on a blog written in Hack, running on HHVM with MySQL.\n\nLog in at /admin/login to write, edit or delete posts.'),
('How this blog works', 'how-this-blog-works',
 'nginx serves static files from public/ and sends every other request to a single Hack front controller.\n\nThe front controller routes the request, talks to MySQL through HHVM''s async MySQL client, and renders HTML.');

INSERT INTO comments (post_id, author, body) VALUES
(1, 'Ada', 'Nice to see Hack in action!');
