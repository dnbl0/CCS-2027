# frozen_string_literal: true

module CatalogConfig
  # The search field menu (all fields, title, creator, subject, description, accession number). The qf/pf values are in the /select handler of solr/conf/solrconfig.xml.
  module SearchFields
    def self.apply(config)
      # ================================================================
      # Search fields
      # The qf/pf values are defined in the /select handler in solr/conf/solrconfig.xml
      # ================================================================
      config.add_search_field "all_fields", label: "All Fields"

      config.add_search_field("title") do |field|
        field.solr_parameters = {
          'spellcheck.dictionary': "title",
          qf: "${title_qf}",
          pf: "${title_pf}"
        }
      end

      config.add_search_field("creator") do |field|
        # No spellcheck.dictionary override: the "author" dictionary is built from
        # author_spell, which is fed by author_tsim (not populated)
        field.solr_parameters = {
          qf: "${creator_qf}",
          pf: "${creator_pf}"
        }
      end

      config.add_search_field("subject") do |field|
        field.solr_parameters = {
          'spellcheck.dictionary': "subject",
          qf: "${subject_qf}",
          pf: "${subject_pf}"
        }
      end

      # Full text (CCS-36): the text inside PDFs. Offered only when the core has the field (PdfTextIndex); not in the advanced form.
      config.add_search_field("full_text") do |field|
        field.label = "Full text (PDF)"
        field.if = ->(_context, _field) { PdfTextIndex.available? }
        field.include_in_advanced_search = false
        field.solr_parameters = { qf: "${pdf_qf}", pf: "${pdf_pf}" }
      end

      # Chinese, Japanese and Korean (CCS-56): the CJK fields only, found by any run of characters. Offered only when the core has the
      # fields (CjkIndex); the qf is in the /select handler. Not in the advanced form, which lists the fields without asking.
      config.add_search_field("cjk") do |field|
        field.label = "Chinese, Japanese, Korean"
        field.if = ->(_context, _field) { CjkIndex.available? }
        field.include_in_advanced_search = false
        field.solr_parameters = { qf: "${cjk_qf}", pf: "${cjk_pf}" }
      end

      # Vernon records only (the EMu export has no description column)
      config.add_search_field("description") do |field|
        field.solr_parameters = {
          qf: "description_tsim",
          pf: "description_tsim"
        }
      end

      # Accession number (CCS-561), after Description in the menu and in the Advanced search form (the Jira ACs). The number is
      # matched exactly or as the start of the record's number (AccessionSearch): in the search box by the query builder, in the
      # Advanced search form by AdvancedRules.
      config.add_search_field(AccessionSearch::KEY) do |field|
        field.label = "Accession number"
        field.query_builder = AccessionSearch.method(:build_query)
      end
    end
  end
end
