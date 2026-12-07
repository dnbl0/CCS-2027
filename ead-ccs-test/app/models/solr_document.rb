# frozen_string_literal: true

# Represents a single document returned from Solr
class SolrDocument
  include Blacklight::Solr::Document

  # self.unique_key = 'id'

  # The most Related records a record page shows (NexusCcs::RelatedRecordsComponent)
  RELATED_LIMIT = 4
  # The More Like This matches asked of Solr (CatalogController's mlt.count): enough that four with pictures are left once removed
  # records and records without a picture are taken out
  RELATED_CANDIDATES = RELATED_LIMIT * 6

  # Blacklight's More Like This: the records Solr found like this one, from the record page's request (CatalogController's
  # default_document_solr_params). Solr does not apply filter queries to these, so a removed record (CCS-112) is dropped here. Only
  # records with a picture the visitor may see are offered (Dean, 7 Dec 2026).
  def more_like_this
    super.reject { |related| SuppressedRecord.suppressed?(related.id) }.select(&:picture?).first(RELATED_LIMIT)
  end

  # True when the record has a picture this visitor may see: the result card's rule (NexusCcs::ResultCardComponent#media_path)
  def picture?
    self["thumbnail_path_ssi"].present? && AccessPolicy.view?(self) && !Sensitivity.sensitive?(self)
  end

  # DublinCore uses the semantic field mappings below to assemble an OAI-compliant Dublin Core document
  # Semantic mappings of solr stored fields. Fields may be multi or
  # single valued. See Blacklight::Document::SemanticFields#field_semantics
  # and Blacklight::Document::SemanticFields#to_semantic_values
  # Recommendation: Use field names from Dublin Core
  use_extension(Blacklight::Document::DublinCore)
end
