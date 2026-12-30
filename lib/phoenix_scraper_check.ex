defmodule PhoenixScraperCheck do
  @moduledoc """
  An "Are you human?" page for the visitors of a Phoenix site who look like scrapers and AI crawlers, and only for them.

  In the supervision tree, before the endpoint, with its settings in `config :my_app, PhoenixScraperCheck, ...`:

      {PhoenixScraperCheck, otp_app: :my_app},
      MyAppWeb.Endpoint

  And in the endpoint, between the session and the router:

      plug Plug.Session, @session_options
      plug PhoenixScraperCheck
      plug MyAppWeb.Router

  It takes every setting of `ScraperCheck.Settings`, and:

    * `:user_key` - who has this in the session is signed in, and never asked. Left out: `:user_token`, the one of `mix phx.gen.auth`. nil for a site
      where nobody signs in
    * `:template` - may also be a function component: it gets the fields of `ScraperCheck.Page` as assigns

  `ScraperCheck` has the functions for you: `ScraperCheck.explain("203.0.113.9")`, `ScraperCheck.totals(7)`.
  """

  @behaviour Plug

  require Logger

  @doc false
  def child_spec(options), do: %{id: __MODULE__, start: {__MODULE__, :start_link, [options]}}

  @doc "Starts it. What is given here goes before what is in the config."
  def start_link(options) do
    {app, given} = Keyword.pop(options, :otp_app)
    settings = if app, do: app |> Application.get_env(__MODULE__, []) |> Keyword.merge(given), else: given
    {key, settings} = Keyword.pop(settings, :user_key, :user_token)

    settings
    |> Keyword.put(:signed_in, signed_in(settings[:signed_in], key, :atomics.new(1, [])))
    |> Keyword.replace_lazy(:template, &(&1 && html(&1)))
    |> ScraperCheck.start_link()
  end

  @impl true
  defdelegate init(options), to: ScraperCheck.Plug

  @impl true
  defdelegate call(conn, options), to: ScraperCheck.Plug

  # Only asked about somebody who would get the check.
  defp signed_in(own, key, told), do: fn conn -> (is_function(own, 1) && own.(conn)) || (key && in_session?(conn, key, told)) || false end

  defp in_session?(conn, key, told) do
    if is_map_key(conn.private, :plug_session_fetch) or is_map_key(conn.private, :plug_session) do
      # What this reads isn't kept: the visit goes on as it came.
      conn |> Plug.Conn.fetch_session() |> Plug.Conn.get_session(key) != nil
    else
      if :atomics.exchange(told, 1, 1) == 0 do
        Logger.warning(
          "scraper-check: put `plug PhoenixScraperCheck` after `plug Plug.Session`, or it can't see who is signed in (user_key: nil if nobody signs in)"
        )
      end

      false
    end
  end

  defp html(template) when is_function(template, 1) do
    fn page ->
      case page |> Map.from_struct() |> template.() do
        text when is_binary(text) -> text
        # HEEx, or {:safe, ...}
        made -> Phoenix.HTML.Safe.to_iodata(made)
      end
    end
  end

  # Said by the core, with everything else that is wrong.
  defp html(wrong), do: wrong
end
