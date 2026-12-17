# frozen_string_literal: true

RSpec.describe SmmPanel::Connection do
  subject(:connection) do
    described_class.new(base_url: url, api_key: PanelRequestHelpers::API_KEY, open_timeout: 1, read_timeout: 2)
  end

  let(:url) { "https://panel.example/api/v2" }

  describe "#post" do
    it "sends a form-encoded POST with the key, the action and its parameters" do
      stub_panel(url, action: "status", params: { orders: "1,2" }, body: {})

      connection.post("status", orders: "1,2")

      expect(
        a_request(:post, url).with(headers: { "Content-Type" => "application/x-www-form-urlencoded",
                                              "User-Agent" => "smm_panel/#{SmmPanel::VERSION} (Ruby #{RUBY_VERSION})" })
      ).to have_been_made.once
    end

    it "returns the parsed JSON answer" do
      stub_panel(url, action: "balance", body: { balance: "1.5", currency: "EUR" })

      expect(connection.post("balance")).to eq("balance" => "1.5", "currency" => "EUR")
    end

    context "when the panel answers with an error" do
      it "raises an ApiError with the panel's message" do
        stub_panel(url, action: "balance", body: { error: "Invalid API key" })

        expect { connection.post("balance") }.to raise_error(SmmPanel::ApiError, "Invalid API key") { |error|
          expect(error).to have_attributes(response: { "error" => "Invalid API key" }, http_status: 200)
        }
      end

      it "understands panels that use error_msg" do
        stub_panel(url, action: "balance", body: { error_msg: "Invalid key", error_type: "auth" })

        expect { connection.post("balance") }.to raise_error(SmmPanel::ApiError, "Invalid key")
      end

      it "prefers the panel's message over the HTTP status" do
        stub_panel(url, action: "balance", body: { error: "Invalid API key" }, status: 401)

        expect { connection.post("balance") }.to raise_error(SmmPanel::ApiError, "Invalid API key")
      end
    end

    context "when the answer is unusable" do
      it "raises a ResponseError for a server error" do
        stub_request(:post, url).to_return(status: 502, body: "{}")

        expect { connection.post("balance") }.to raise_error(SmmPanel::ResponseError, /HTTP 502/) { |error|
          expect(error.http_status).to eq(502)
        }
      end

      it "raises a ResponseError for a body that is not JSON" do
        stub_request(:post, url).to_return(status: 503, body: "<html>Maintenance</html>")

        expect { connection.post("balance") }.to raise_error(SmmPanel::ResponseError, /not JSON \(HTTP 503\)/)
      end
    end

    context "when the transport fails" do
      {
        Errno::ECONNREFUSED => SmmPanel::ConnectionError,
        SocketError => SmmPanel::ConnectionError,
        Net::OpenTimeout => SmmPanel::ConnectionError,
        OpenSSL::SSL::SSLError => SmmPanel::ConnectionError,
        Net::ReadTimeout => SmmPanel::TimeoutError,
        Errno::ECONNRESET => SmmPanel::ResponseError
      }.each do |transport_error, gem_error|
        it "raises #{gem_error} for #{transport_error}" do
          stub_request(:post, url).to_raise(transport_error)

          expect { connection.post("add") }.to raise_error(gem_error)
        end
      end

      it "treats a read timeout as an unusable answer, not as undelivered" do
        expect(SmmPanel::TimeoutError.ancestors).to include(SmmPanel::ResponseError)
      end

      it "never puts the API key in the error message" do
        stub_request(:post, url).to_raise(SocketError.new("getaddrinfo failed"))

        expect { connection.post("balance") }.to raise_error(SmmPanel::ConnectionError) { |error|
          expect(error.message).not_to include(PanelRequestHelpers::API_KEY)
        }
      end
    end
  end

  it "never shows the API key when inspected" do
    expect(connection.inspect).not_to include(PanelRequestHelpers::API_KEY)
  end
end
