# Hack Blog

A small blog written in [Hack](https://docs.hhvm.com/hack/), running on HHVM with nginx and MySQL in Docker.

- Posts with comments
- Admin login to write, edit and delete posts and comments
- Clean URLs (`/post/hello-world`)

## Setup

Create a `.env` file in the project folder:

```env
BLOG_TITLE="Hack Blog"
DB_NAME=blog
DB_USER=blog
DB_PASSWORD=change-me
MYSQL_ROOT_PASSWORD=change-me-too
ADMIN_PASSWORD=your-admin-password
APP_SECRET=a-long-random-string
```

Generate a random `APP_SECRET` with `openssl rand -hex 32`.

## Run

```sh
docker compose up -d
```

- Blog: http://localhost:8080
- Admin: http://localhost:8080/admin/login
- MySQL: `127.0.0.1:3307`

Stop with `docker compose down`. To also delete the database, run `docker compose down -v`.

## Project structure

```
public/      web root: index.hack (front controller), style.css
src/         app code: routing, views, database, auth
db/init.sql  tables and sample posts (runs on first start)
```

## Type checking

```sh
docker compose exec hhvm hh_client
```

## Apple Silicon

HHVM only ships Intel images, so Docker runs it with Rosetta. The HHVM command in
`docker-compose.yaml` sets `Eval.MaxHotTextHugePages=0` because HHVM crashes under
Rosetta without it.
