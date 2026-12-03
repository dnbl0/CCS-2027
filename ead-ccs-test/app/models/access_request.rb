# frozen_string_literal: true

# A visitor's request to the collection team about a record: "Contact us" on the record page (CCS-47, CCS-501) and the
# "Request access" links of a record whose digital assets are gated (CCS-69). The visitor chooses what the request is about
# (OFFERED_TYPES, in the order of the Jira story); a not-licensed record (AccessPolicy tier :request) starts on "view", a
# view-only one on "use". The request is made without a login, so it holds the requester's name and email; staff action it from
# `bin/rails access_requests:export` until an admin screen exists. Nothing is emailed.
class AccessRequest < ApplicationRecord
  # What a visitor can ask for, in the order the form lists them
  OFFERED_TYPES = %w[use view more_information digitisation physical_access contribute].freeze
  # "download" is what a view-only record was asked for before CCS-501 (it is now "use"); kept so those requests still read
  REQUEST_TYPES = (OFFERED_TYPES + %w[download]).freeze
  STATUSES = %w[pending approved declined].freeze
  # The longest value accepted for each text field (the form shows them as maxlength too)
  LIMITS = { name: 200, email: 254, organisation: 200, purpose: 2000 }.freeze

  # The request type a record's tier calls for: nil for an open record, which needs no request. withheld: some of the record's
  # assets are withheld while others are shown (AccessPolicy.withheld_assets), so seeing them is what is asked for.
  def self.request_type_for(tier, withheld: false) = withheld ? "view" : { request: "view", view_only: "use" }[tier]

  # The request type the form starts on: the one asked for (a link may name one), else the one the record's tier calls for
  def self.starting_type(asked, tier, withheld: false) = OFFERED_TYPES.include?(asked.to_s) ? asked.to_s : request_type_for(tier, withheld: withheld)

  validates :document_id, :document_title, :name, :email, :purpose, presence: true
  validates :request_type, inclusion: { in: REQUEST_TYPES }
  validates :status, inclusion: { in: STATUSES }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  LIMITS.each { |field, max| validates field, length: { maximum: max } }

  # The same request arriving again within this many seconds is a double click or a retry, not a second request
  DOUBLE_SUBMIT_SECONDS = 600

  # Saves the request once, however many times it arrives (CCS-147): two requests at once are made to take turns by a lock on the
  # record, email and kind, and the second is answered with the first. Returns the request (check persisted?; errors if invalid).
  def self.submit(attributes)
    request = new(attributes)
    return request unless request.valid?

    transaction do
      lock_key = [ "access_request", request.document_id, request.email.downcase, request.request_type ].join(":")
      connection.execute(sanitize_sql_array([ "SELECT pg_advisory_xact_lock(hashtext(?))", lock_key ]))
      earlier = where(document_id: request.document_id, request_type: request.request_type, name: request.name, purpose: request.purpose)
                .where("lower(email) = ?", request.email.downcase).where(created_at: DOUBLE_SUBMIT_SECONDS.seconds.ago..).first
      earlier || request.tap(&:save)
    end
  end

  scope :pending, -> { where(status: "pending") }

  def view? = request_type == "view"
end
