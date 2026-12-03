# frozen_string_literal: true

# Represents a single document returned from Solr
class SolrDocument
  include Blacklight::Solr::Document

  # self.unique_key = 'id'

  # The most Related records a record page shows (NexusCcs::RelatedRecordsComponent)
  RELATED_LIMIT = 4

  # Blacklight's More Like This: the records Solr found like this one, from the record page's request (CatalogController's
  # default_document_solr_params). Solr does not apply filter queries to these, so a removed record (CCS-112) is dropped here.
  def more_like_this
    super.reject { |related| SuppressedRecord.suppressed?(related.id) }.first(RELATED_LIMIT)
  end

  # DublinCore uses the semantic field mappings below to assemble an OAI-compliant Dublin Core document
  # Semantic mappings of solr stored fields. Fields may be multi or
  # single valued. See Blacklight::Document::SemanticFields#field_semantics
  # and Blacklight::Document::SemanticFields#to_semantic_values
  # Recommendation: Use field names from Dublin Core
  use_extension(Blacklight::Document::DublinCore)
end
