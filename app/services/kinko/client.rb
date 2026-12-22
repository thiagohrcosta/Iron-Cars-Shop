require "net/http"

module Kinko
  # Iron Cars Shop's side of the Kinko Payments merchant API: it charges buyers,
  # pays sellers out with the shop's secret key, and verifies the webhooks
  # Kinko signs. See docs/integrating-kinko.md in the Kinko repository.
  class Client
    class Error < StandardError
      attr_reader :code, :http_status

      def initialize(message = nil, code: nil, http_status: nil)
        super(message)
        @code = code
        @http_status = http_status
      end

      # No answer, a 5xx or a 429: Kinko may not have acted, so the same
      # Idempotency-Key can safely be tried again. A 4xx is a refusal.
      def retryable?
        http_status.nil? || http_status >= 500 || http_status == 429
      end
    end

    SIGNATURE_TOLERANCE = 5.minutes

    def initialize(api_url: ENV["KINKO_API_URL"], secret_key: ENV["KINKO_SECRET_KEY"],
                   webhook_secret: ENV["KINKO_WEBHOOK_SECRET"])
      @api_url = api_url.to_s.chomp("/")
      @secret_key = secret_key
      @webhook_secret = webhook_secret
    end

    # The Idempotency-Key makes a retry return the charge Kinko already created.
    def create_charge(amount_cents:, description:, external_reference:, idempotency_key:, success_url:, cancel_url:, metadata: {})
      request = Net::HTTP::Post.new(uri("/api/v1/merchant/payment_requests"))
      request["Idempotency-Key"] = idempotency_key
      request["Content-Type"] = "application/json"
      request.body = {
        amount_cents: amount_cents, description: description, external_reference: external_reference,
        success_url: success_url, cancel_url: cancel_url, metadata: metadata
      }.to_json

      perform(request)
    end

    # Pays another Kinko account (a seller) from the shop's balance. A 2xx
    # means the money moved. Retrying with the same key never pays twice.
    def create_payout(destination_account_uuid:, amount_cents:, description:, external_reference:, idempotency_key:, metadata: {})
      request = Net::HTTP::Post.new(uri("/api/v1/merchant/payouts"))
      request["Idempotency-Key"] = idempotency_key
      request["Content-Type"] = "application/json"
      request.body = {
        destination_account_uuid: destination_account_uuid, amount_cents: amount_cents, description: description,
        external_reference: external_reference, metadata: metadata
      }.to_json

      perform(request)
    end

    def retrieve_charge(id)
      perform(Net::HTTP::Get.new(uri("/api/v1/merchant/payment_requests/#{ERB::Util.url_encode(id)}")))
    end

    # Public SVG of a payment code, for the buyer to scan with the Kinko app.
    def qr_code_url(code)
      "#{api_url}/api/v1/payment_requests/#{ERB::Util.url_encode(code)}/qr"
    end

    # Kinko-Signature: t=<unix time>,v1=<hex HMAC-SHA256 of "<t>.<raw body>">.
    # Right after a secret rotation a delivery carries two v1 values; either may match.
    def construct_event(payload:, signature:, now: Time.current)
      raise Error, "Kinko webhook secret is not configured" if webhook_secret.blank?

      pairs = signature.to_s.split(",").filter_map { |pair| pair.strip.split("=", 2) if pair.include?("=") }
      timestamp = Integer(pairs.find { |key, _| key == "t" }&.last, exception: false)
      signatures = pairs.filter_map { |key, value| value if key == "v1" }
      raise Error, "Stale or malformed Kinko signature" unless timestamp && (now.to_i - timestamp).abs <= SIGNATURE_TOLERANCE

      expected = OpenSSL::HMAC.hexdigest("SHA256", webhook_secret, "#{timestamp}.#{payload}")
      raise Error, "Invalid Kinko signature" unless signatures.any? { |given| ActiveSupport::SecurityUtils.secure_compare(expected, given) }

      JSON.parse(payload)
    end

    private

    attr_reader :api_url, :secret_key, :webhook_secret

    def uri(path)
      raise Error, "Kinko is not configured" if api_url.blank? || secret_key.blank?

      URI("#{api_url}#{path}")
    end

    def perform(request)
      request["Authorization"] = "Bearer #{secret_key}"
      request["Accept"] = "application/json"

      response = Net::HTTP.start(request.uri.hostname, request.uri.port, use_ssl: request.uri.scheme == "https",
                                 open_timeout: 5, read_timeout: 15) { |http| http.request(request) }
      body = JSON.parse(response.body.to_s)
      return body if response.is_a?(Net::HTTPSuccess)

      code = body.dig("error", "code")
      raise Error.new("Kinko #{code || response.code}: #{body.dig("error", "message")}", code: code, http_status: response.code.to_i)
    rescue JSON::ParserError, SystemCallError, IOError, Timeout::Error, OpenSSL::SSL::SSLError => error
      raise Error, "Kinko request failed: #{error.class}"
    end
  end
end
