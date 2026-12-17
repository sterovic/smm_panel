# frozen_string_literal: true

# Stubs panel API calls at the HTTP boundary, so specs exercise the real
# request building and response parsing.
module PanelRequestHelpers
  API_KEY = "test-api-key"

  # Stubs one action. The stub only matches when the form body holds exactly
  # the API key, the action and the given params, so a spec also proves no
  # extra parameter was sent.
  def stub_panel(url, action:, params: {}, fixture: nil, body: nil, status: 200)
    form = { "key" => API_KEY, "action" => action }.merge(params.to_h { |key, value| [key.to_s, value.to_s] })
    response_body = fixture ? fixture_json(fixture) : JSON.generate(body)

    stub_request(:post, url)
      .with(body: form)
      .to_return(status: status, body: response_body, headers: { "Content-Type" => "application/json" })
  end

  def fixture_json(path)
    File.read(File.join(__dir__, "..", "fixtures", "#{path}.json"))
  end
end
