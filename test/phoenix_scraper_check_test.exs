defmodule PhoenixScraperCheckTest do
  # A real endpoint and router. No provider is ever called: only the wrong answer, an empty one, is given here.
  use ExUnit.Case

  import ExUnit.CaptureLog
  import Phoenix.Component
  import Phoenix.ConnTest
  import Plug.Conn

  @endpoint Shop.Endpoint
  @home "8.20.30.40"
  @cloud "3.10.20.30"
  @agent "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36"

  defp start(more \\ []), do: start_supervised!({PhoenixScraperCheck, [otp_app: :shop] ++ more})

  defp from(address, conn \\ build_conn()) do
    for {name, value} <- ["user-agent": @agent, "accept-language": "en", "sec-fetch-mode": "navigate", "x-real-ip": address, accept: "text/html"],
        reduce: conn do
      conn -> put_req_header(conn, to_string(name), value)
    end
  end

  test "a site" do
    me = self()
    start(on_asked: fn _, why -> send(me, why) end)
    assert @home |> from() |> get("/") |> response(200) == "the page"
    page = @cloud |> from() |> get("/item/1?a=1")
    assert html_response(page, 403) =~ ~s(value="/item/1?a=1")
    assert_receive "cloud"
    assert @cloud |> from() |> get("/api/a") |> response(200) == "the page"
    assert @cloud |> from() |> post("/api/sent", %{"a" => "1"}) |> response(200) == "sent 1"
    assert @cloud |> from() |> head("/") |> response(403) == ""
    assert [{_, %{"cloud" => 2}}] = ScraperCheck.totals(1)
  end

  test "its own page: no token of the site's is needed" do
    start()
    assert @home |> from() |> get("/are-you-human/") |> html_response(200) =~ "site-key"
    failed = @cloud |> from() |> post("/are-you-human/", %{"next" => "/item/1", "why" => "cloud", "cf-turnstile-response" => ""})
    assert html_response(failed, 403) =~ ~s(role="alert")
    assert html_response(failed, 403) =~ ~s(value="/item/1")
    assert @cloud |> from() |> get("/are-you-human/style.css") |> response(200) =~ "{"
  end

  test "signed in" do
    start()
    signed_in = @home |> from() |> get("/sign-in")
    assert @cloud |> from(recycle(signed_in)) |> get("/") |> response(200) == "the page"
    assert @cloud |> from() |> get("/") |> response(403)
  end

  test "signed in some other way, or nobody ever" do
    start(user_key: nil, signed_in: &(get_req_header(&1, "x-me") != []))
    signed_in = @home |> from() |> get("/sign-in")
    assert @cloud |> from(recycle(signed_in)) |> get("/") |> response(403)
    assert @cloud |> from() |> put_req_header("x-me", "1") |> get("/") |> response(200)
  end

  test "before the session it says so, once" do
    start()
    conn = from(@cloud, build_conn(:get, "/"))
    log = capture_log(fn -> for _ <- 1..2, do: assert(PhoenixScraperCheck.call(conn, PhoenixScraperCheck.init([])).status == 403) end)
    assert log |> String.split("after `plug Plug.Session`") |> length() == 2
  end

  def own_page(assigns) do
    ~H"""
    <form action={@action} method="post"><input name="next" value={@next} /><div class={@provider["css_class"]} data-sitekey={@site_key}></div></form>
    """
  end

  test "a page of your own" do
    start(template: &own_page/1)
    page = @cloud |> from() |> get("/item/1?a=1&b=2") |> html_response(403)
    assert page =~ ~s(value="/item/1?a=1&amp;b=2") and page =~ ~s(class="cf-turnstile" data-sitekey="site-key")
  end

  test "switched off, not running, and wrong" do
    assert @cloud |> from() |> get("/") |> response(200) == "the page"
    start(enabled: false)
    assert @cloud |> from() |> get("/") |> response(200) == "the page"
    Process.flag(:trap_exit, true)
    assert_raise ArgumentError, fn -> PhoenixScraperCheck.start_link(provider: "x", template: 5) end
  end
end
