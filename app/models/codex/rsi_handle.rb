require "net/http"

module Codex
  # Checks that a Star Citizen (RSI) handle exists, by asking robertsspaceindustries.com for the
  # citizen's dossier page. Used when someone signs up for an event, so the roster holds handles
  # the host can send in-game party invites to. (Proving the handle belongs to the person is the
  # separate account-level RSI verify, User#rsi_verify.)
  module RsiHandle
    FORMAT = /\A[\w-]{1,60}\z/

    module_function

    def valid_format?(handle)
      handle.to_s.match?(FORMAT)
    end

    def exists?(handle)
      return false unless valid_format?(handle)

      uri = URI.parse("https://robertsspaceindustries.com/en/citizens/#{handle}")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 5
      http.read_timeout = 5
      http.request_head(uri.path).code == "200"
    rescue StandardError => e
      Rails.logger.warn("[RsiHandle] lookup failed for #{handle}: #{e.class}: #{e.message}")
      false
    end
  end
end
