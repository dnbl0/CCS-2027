# frozen_string_literal: true

module RelatedRecords
  # Why a related record is related (decision 27): the strongest field it shares with the record, as a line for its card, "Same
  # maker: Bernard Hall". Fields are tried in FIELDS order (maker, named collection, subject, then the most specific kind of object
  # they share); a general value ("Work", "Art and design", "Unknown") is no reason. Nil when they share none: a reason is never
  # invented. Values are compared without case or surrounding space; a maker's "Last, First" is shown as people read it.
  class Reason
    FIELDS = [ [ "creator_ssim", :maker ], [ "named_collection_ssim", :named_collection ], [ "subject_ssim", :subject ],
               [ "classification_ssim", :kind ] ].freeze
    GENERAL = [ "work", "works", "art and design", "unknown", "unidentified", "various", "archive", "object" ].freeze

    def self.for(record, related)
      FIELDS.each do |field, label|
        shared = shared_values(record[field], related[field])
        shared = shared.last(1) if label == :kind # the most specific: classifications run general to specific
        return new(label, display(label, shared.first)) if shared.any?
      end
      nil
    end

    # A value that says something ("Bernard Hall", "etchings"), not a general one ("Work", "Unknown") or a blank
    def self.specific?(value) = (k = key(value)).present? && !GENERAL.include?(k)

    # A maker as people read the name: "Hall, Bernard" is "Bernard Hall"
    def self.person(value)
      last, first = value.to_s.split(",", 2).map(&:squish)
      first.present? ? "#{first} #{last}" : last
    end

    def self.shared_values(mine, theirs)
      wanted = Array(theirs).map { |value| key(value) }
      Array(mine).select { |value| specific?(value) && wanted.include?(key(value)) }
    end

    def self.key(value) = value.to_s.squish.downcase

    def self.display(label, value) = label == :maker ? person(value) : value.to_s.squish
    private_class_method :shared_values, :key, :display

    attr_reader :label, :value

    def initialize(label, value)
      @label, @value = label, value
    end

    def to_s = I18n.t("nexus_ccs.related_reason.#{label}", value: value)
  end
end
