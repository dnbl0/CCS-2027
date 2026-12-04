# frozen_string_literal: true

module NexusCcs
  # "Contact the collection team" on a record page (CCS-47): how to ask the record's collection about it. Collections with
  # an email address get a mailto link that starts a message with the record's ID as the subject and its title, link and
  # accession number in the body, so the team knows which record it is about (the Jira story: the team must know where a
  # request came from). Museums & Collections' collections get the Smartsheet form, which opens in a new tab. A collection
  # not in CollectionContact points to the Help page. Above them, "Contact us" (CCS-501) opens the site's own request form
  # (AccessRequestsController), which asks what the request is about; "Request access" opens the same form for a gated record.
  class ContactCollectionComponent < ViewComponent::Base
    # heading_level: 3 inside another card (RecordAboutComponent); 2 where the card is its own section (the record page's side column)
    def initialize(document:, url:, heading_level: 3)
      @document = document
      @url = url
      @heading_level = heading_level.to_i.clamp(2, 3)
    end

    attr_reader :document, :url, :heading_level

    def collection = Array(document["collection_ssim"]).first
    def contact = @contact ||= CollectionContact.for(collection)
    def title = Array(document["title_tsim"]).first.presence || document.id
    def accession_number = document.first("accession_number_ssim").presence

    # What the team calls the record: its UoM ID (RecordDocumentComponent), which is also the id in its link
    def persistent_id = CollectionIdentifier.uom_id(document.id)

    def mailto = contact.mailto(document: document, url: url)

    def request_access? = AccessPolicy.tier(document) != :open || AccessPolicy.withheld_assets(document).positive?
    def request_access_path = AccessPolicy.request_path(document)

    # The Contact us form for this record (CCS-501). A gated record's form starts on the request its tier calls for.
    def contact_path = AccessPolicy.request_path(document)
  end
end
