Application.put_env(:phoenix, :json_library, Jason)

Application.put_env(:shop, Shop.Endpoint,
  adapter: Phoenix.Endpoint.Cowboy2Adapter,
  server: false,
  secret_key_base: String.duplicate("x", 64),
  render_errors: [formats: [html: Shop.ErrorHTML], layout: false]
)

Application.put_env(:shop, PhoenixScraperCheck,
  site_key: "site-key",
  secret_key: "secret-key",
  lists_file: Path.expand("test-lists.bin", __DIR__),
  address_header: "x-real-ip",
  exempt_paths: ["/api/"]
)

defmodule Shop.ErrorHTML do
  def render(_, _), do: "an error"
end

defmodule Shop.Pages do
  use Phoenix.Controller, formats: [:html]
  import Plug.Conn

  def page(conn, _), do: text(conn, "the page")
  def sign_in(conn, _), do: conn |> put_session(:user_token, "a token") |> text("signed in")
  def sent(conn, params), do: text(conn, "sent " <> params["a"])
end

defmodule Shop.Router do
  use Phoenix.Router, helpers: false
  import Plug.Conn
  import Phoenix.Controller

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  scope "/", Shop do
    pipe_through(:browser)
    get("/", Pages, :page)
    get("/item/:id", Pages, :page)
    get("/sign-in", Pages, :sign_in)
  end

  scope "/api", Shop do
    get("/a", Pages, :page)
    post("/sent", Pages, :sent)
  end
end

defmodule Shop.Endpoint do
  use Phoenix.Endpoint, otp_app: :shop

  plug(Plug.Parsers, parsers: [:urlencoded, :multipart, :json], pass: ["*/*"], json_decoder: Jason)
  plug(Plug.MethodOverride)
  plug(Plug.Head)
  plug(Plug.Session, store: :cookie, key: "_shop_key", signing_salt: "abcdefgh", same_site: "Lax")
  plug(PhoenixScraperCheck)
  plug(Shop.Router)
end

{:ok, _} = Supervisor.start_link([Shop.Endpoint], strategy: :one_for_one)
ExUnit.start()
