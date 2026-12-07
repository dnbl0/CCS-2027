# frozen_string_literal: true

# Pictures that exist only as a small preview. The Library's Digitised Collections repository (minerva-access.unimelb.edu.au, the
# source of its records in data/harvested.csv) gives a 150 px thumbnail and nothing larger that a page can show (its originals are
# large files or PDFs, with no image service). Stretched to fill a card they blur, so they are shown at their own size, centred,
# never enlarged (Dean, 7 Dec 2026): the cards give them CLASS and components/natural_size.css does the rest.
module SmallPicture
  HOSTS = %w[minerva-access.unimelb.edu.au].freeze
  CLASS = "is-natural-size"

  module_function

  def small?(url)
    HOSTS.include?(URI.parse(url.to_s).host)
  rescue URI::InvalidURIError
    false
  end

  # The class for the picture's img: CLASS for a small one, else nil
  def html_class(url) = (CLASS if small?(url))
end
