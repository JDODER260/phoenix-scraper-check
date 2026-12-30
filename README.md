# phoenix-scraper-check

An **"Are you human?" page for the visitors of your Phoenix site who look like scrapers and AI crawlers**, and only for them.

Most people never see it. A visitor who does ticks a box once and isn't asked again for 12 hours. **No address is ever blocked**:
everybody gets the check instead, so a real person behind a VPN can go on.

## Set it up

Phoenix 1.7 and 1.8, with or without LiveView. Elixir 1.18 or newer.

```elixir
{:phoenix_scraper_check, "~> 0.1"}
```

1. Make two free keys for your site at [Cloudflare Turnstile](https://www.cloudflare.com/products/turnstile/) (or hCaptcha, or reCAPTCHA v2).
   Your site doesn't have to be behind Cloudflare.
2. In `config/runtime.exs`:

```elixir
config :my_app, PhoenixScraperCheck,
  site_key: System.get_env("TURNSTILE_SITE_KEY"),
  secret_key: System.get_env("TURNSTILE_SECRET_KEY"),
  lists_file: "/var/lib/my_app/addresses.bin",
  auto_update: true,                       # it downloads the address lists by itself, now and every week
  address_header: "x-real-ip",             # what your own proxy writes the visitor's address in. "" without a proxy
  exempt_paths: ["/api/", "/webhooks/"],   # what programs are meant to use
  contact: "help@example.com"              # for who can't do the check
```

3. In `lib/my_app/application.ex`, just before the endpoint:

```elixir
{PhoenixScraperCheck, otp_app: :my_app},
MyAppWeb.Endpoint
```

4. In `lib/my_app_web/endpoint.ex`, between the session and the router:

```elixir
plug Plug.Session, @session_options
plug PhoenixScraperCheck
plug MyAppWeb.Router
```

The first download takes a minute or two. Until there are keys and lists, nobody is asked anything. To see who would be asked first, set `only_watch: true`.

**An API isn't a page.** Programs are supposed to use it, so it belongs in `exempt_paths`.

## Who is asked

Programs that say they are scrapers, addresses of known scrapers, rented servers, VPNs and Tor, browsers that don't send what a real one always
sends, whoever asks for hidden files like `/.env`, and anybody who opens more than 60 different pages in a minute.

**Never asked:** people who are signed in, whoever passed, the real crawlers of Google, Bing, Apple and DuckDuckGo,
uptime monitors, your own server, and anything but opening a page. When something breaks (the store, the lists, the provider), the visitor gets through.

## In Phoenix

* **Signed in:** whoever signed in with `mix phx.gen.auth` is never asked. For another way: `user_key: :user_id` is what your session holds for somebody signed in, or
  `signed_in: &MyAppWeb.Auth.signed_in?/1`. A site where nobody signs in: `user_key: nil`.
* **LiveView:** the first page load is what is asked about. The socket and moving about inside of it are never touched, and aren't counted as pages.
* **Files:** what `Plug.Static` serves never gets here.
* **Your own page:** `template: &MyAppWeb.CheckHTML.page/1`, a function component. It gets the fields of `ScraperCheck.Page` as assigns: `@action`, `@next`, `@why`,
  `@site_key`, `@provider`, `@words`. Its form needs no `_csrf_token`: the check answers before your router.
* **Behind a proxy** set the header yourself, so a visitor can't. In nginx: `proxy_set_header X-Real-IP $remote_addr;`. The header is only believed from the same
  machine, a private network, and `trusted_proxies`.
* **Several servers:** each counts for itself, so the page limits are that many times as high. To share, with [redix](https://hexdocs.pm/redix):
  `store: {ScraperCheck.RedixStore, MyApp.Redix}`.

To see what it does, in `bin/my_app remote` or on a page only you can open: `ScraperCheck.totals(7)` is who was asked, day by day,
`ScraperCheck.explain("203.0.113.9")` whether an address would be asked, and why, `ScraperCheck.kept_about(address)` what is kept about somebody, and
`forget_about` takes it away. For robots.txt, `ScraperCheck.robots_lines()` asks the AI crawlers to stay out.

## Settings and the rest

[Every setting](https://github.com/JDODER260/scraper-check-elixir#settings) is explained at scraper-check, which holds all the rules.

* Your server sends nothing about your visitors to anybody. Only who is asked meets the provider, who then sees their address and browser.
  [Words for your privacy policy](https://jdoder260.github.io/django-scraper-check/legal/).
* **Not in this version**, but in [the one for Django](https://github.com/JDODER260/django-scraper-check): learning from your own visits, and admin pages.
* A scraper that runs a real browser on a home connection and reads slowly gets in. This makes copying a whole site slow and dear, not impossible.

## Use at your own risk

This comes as it is, with no warranty. You are responsible for your own site and for keeping to the laws that apply to it. As far as the law allows, the
authors aren't liable for anything that comes from using it. [The whole notice](https://github.com/JDODER260/phoenix-scraper-check/blob/main/DISCLAIMER.md).

[MIT](https://github.com/JDODER260/phoenix-scraper-check/blob/main/LICENSE). This project has nothing to do with Cloudflare, hCaptcha, Google or any other company named here.
