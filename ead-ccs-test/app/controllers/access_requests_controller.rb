# frozen_string_literal: true

# Contacting the collection team about a record, without a login (CCS-501, CCS-47, CCS-69): to use or view its digital assets,
# for more information, digitisation, physical access, or to contribute information. The form is linked from the record page's
# "Contact us" button and from the notices of gated records (AccessPolicy.request_path), which start it on the request type the
# record's tier calls for. A request is stored for staff (bin/rails access_requests:export). No email is sent. SSO login and the
# approval screens come later.
class AccessRequestsController < ApplicationController
  include Blacklight::SearchContext # the header's Search results link goes back to the visitor's last search
  include RecordLookup

  layout "pages"

  # How many requests one address may make an hour, and the memory they are counted in. (Rails.cache is a null store in
  # tests, and the count only has to hold for one server process.)
  RATE_LIMIT = 5
  # RATE_LIMIT_STORE=cache counts in Rails.cache instead, which several instances can share (CACHE_STORE; docs/availability-reliability-scalability.md)
  RATE_STORE = ENV["RATE_LIMIT_STORE"] == "cache" ? Rails.cache : ActiveSupport::Cache::MemoryStore.new

  before_action :load_document, only: %i[new create]
  rate_limit to: RATE_LIMIT, within: 1.hour, only: :create, store: RATE_STORE, with: :too_many_requests

  def new
    @access_request = AccessRequest.new(request_type: AccessRequest.starting_type(params[:request_type], @tier, withheld: @withheld))
  end

  def create
    # The hidden field only a script fills in: say nothing, store nothing
    return redirect_to(solr_document_path(@document.id)) if params[:website].present?

    @access_request = AccessRequest.submit(access_request_params.merge(
      document_id: @document.id, document_title: document_title, document_identifier: CollectionIdentifier.new(@document).to_s, request_type: chosen_type
    ))
    if @access_request.persisted?
      # The confirmation shows the requester's details, so only the browser that made the request may open it
      session[:access_request_ids] = (Array(session[:access_request_ids]) + [ @access_request.id ]).uniq.last(20)
      redirect_to access_request_path(@access_request)
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
    raise ActionController::RoutingError, "Not Found" unless Array(session[:access_request_ids]).include?(params[:id].to_i)

    @access_request = AccessRequest.find(params[:id])
    response.headers["Cache-Control"] = "no-store"
  end

  private

  def access_request_params = params.expect(access_request: %i[name email organisation purpose])

  # What the visitor chose, if it is one the form offers; anything else is left blank, so the form asks again
  def chosen_type = params.dig(:access_request, :request_type).to_s.presence_in(AccessRequest::OFFERED_TYPES)

  # The record asked about must be in the index; its title is read here, never taken from the form. Any record can be asked
  # about (Contact us), so an open one is no longer sent back to its page.
  def load_document
    @document = find_record(params[:document_id]) # RecordLookup: 404 when absent, 410 when taken out of the site
    @tier = AccessPolicy.tier(@document)
    @withheld = AccessPolicy.withheld_assets(@document).positive?
  end

  def document_title = helpers.document_presenter(@document).heading.to_s.truncate(500)

  def too_many_requests
    @access_request = AccessRequest.new(access_request_params.merge(request_type: chosen_type))
    flash.now[:alert] = t("nexus_ccs.access_requests.too_many")
    render :new, status: :too_many_requests
  end
end
