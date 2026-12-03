# Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html
Rails.application.routes.draw do
  # Hyphenated addresses (docs/ia-audit-handover.md): the visitor's own pages answer at /saved-searches, /search-history, /my-data and
  # /access-requests; the old underscored ones answer 301 with the query kept. Before Blacklight's engine, so its /search_history redirects.
  %w[saved_searches search_history my_data].each do |old|
    get old, as: "legacy_#{old}", to: redirect(status: 301) { |_params, request| [ "#{old.tr('_', '-')}", request.query_string.presence ].compact.join("?") }
  end
  get "access_requests/new", as: :legacy_access_request, to: redirect(status: 301) { |_params, request| [ "access-requests/new", request.query_string.presence ].compact.join("?") }
  get "search-history", to: "search_history#index", as: :search_history_page
  concern :range_searchable, BlacklightRangeLimit::Routes::RangeSearchable.new
  mount Blacklight::Engine => "/"
  root to: "pages#home"
  concern :searchable, Blacklight::Routes::Searchable.new
  concern :exportable, Blacklight::Routes::Exportable.new

  # The records ticked on the results pages (CCS-40): kept in the session cookie, so not behind the saved records setting below
  resource :selection, only: [ :show, :create ] do
    get "citations"
  end

  # scope constraint to address Rails default :id segment stopping at dots in ids
  scope constraints: { id: %r{[^/]+} } do
    resource :catalog, only: [], as: "catalog", path: "/catalog", controller: "catalog" do
      concerns :searchable
      concerns :range_searchable
    end
    # Blacklight's default record routes, without its Email and SMS pages: the site offers neither (only Cite)
    resources :solr_documents, only: [ :show ], path: "/catalog", controller: "catalog" do
      member { get "citation" }
    end
    # Sensitive records (CCS-227): the visitor's choice to view the assets or not. Export of a record's metadata (CCS-163).
    post "catalog/:id/sensitivity", to: "sensitivity_choices#create", as: :sensitivity_choice
    # The record's images as an IIIF Presentation manifest (CCS-57), and the comparison of records or images side by side (CCS-58)
    get "catalog/:id/manifest.json", to: "manifests#show", as: :manifest, format: false
    get "compare", to: "compare#show", as: :compare
    post "compare/items", to: "compare#create", as: :compare_items
    delete "compare/items/:id", to: "compare#destroy", as: :compare_item
    delete "compare", to: "compare#clear", as: :clear_compare
    get "catalog/:id/metadata", to: "metadata_exports#show", as: :metadata_export
    # The saved list and its Save / Remove requests are a 404 while config.x.saved_records is off (config/application.rb)
    constraints(->(_request) { Rails.configuration.x.saved_records }) do
      resources :bookmarks, only: [ :index, :update, :create, :destroy ] do
        concerns :exportable
        collection do
          delete "clear"
          get "citations"
        end
      end
      resources :saved_searches, only: [ :index, :create, :destroy ], path: "saved-searches"
      # Delete my data (CCS-148): what the site holds against the visitor's cookie, shown, then removed
      resource :my_data, only: [ :show, :destroy ], controller: "my_data", path: "my-data"
      # Named lists (CCS-389); a list's records are added and removed at /lists/:list_id/items
      resources :lists do
        member { get "citations" }
        resources :items, controller: "list_items", only: [ :create, :destroy ]
      end
    end
  end

  # Asking for access to a record (CCS-69): the form, and the confirmation only the requester's own session can open
  resources :access_requests, only: [ :new, :create, :show ], path: "access-requests"

  # The October trial record pages (/stock/:id, /branded-stock/:id) are gone: an old link opens the record's own page
  get "stock/:id(/citation)", to: redirect("catalog/%{id}", status: 301), constraints: { id: %r{[^/]+} }
  get "branded-stock/:id(/citation)", to: redirect("catalog/%{id}", status: 301), constraints: { id: %r{[^/]+} }

  # Browse collections is gone (the sitemap keeps Blacklight's own pages): its address goes to the collection cards on the home
  # page, and each old collection landing page goes to the results filtered to that collection.
  # Take one search out of the history (Blacklight draws /search_history and /search_history/clear)
  delete "search-history/:id", to: "search_history#destroy", as: :search_history_entry, constraints: { id: /\d+/ }

  get "collections", to: redirect("browse/collections", status: 301)
  get "collections/:slug", to: redirect(status: 301) { |params, _request|
    "catalog?#{NexusCcs::SiteNavigation.whole_collection_query(params[:slug]).to_query}"
  }, constraints: ->(request) { NexusCcs::SiteNavigation.facet_value(request.path_parameters[:slug]) }
  get "help", to: "pages#help", as: :help
  # Search tips, Indigenous cultural data and Contact are no longer pages of their own: Indigenous data and Contact
  # are sections of Help, and the old addresses go there.
  get "help/search-tips", to: redirect("catalog/advanced#advanced-search-tips-title", status: 301)
  get "help/indigenous-data", to: redirect("help#indigenous", status: 301)
  get "contact", to: redirect("help#contact-us", status: 301)
  get "about", to: "pages#about", as: :about
  # Browse: the collections and named collections (CCS-19), and the stories, themes and Discover (epic CCS-4). Browse by object type,
  # classification, material, place, time, maker, subject and colour, and the entity pages, were removed on 3 Dec 2026: no approved
  # Jira ticket covers them (Dean; docs/decisions-2027.md row 19, restore guide docs/removed-features-2027.md). Their addresses are 404s.
  get "browse", to: "browse#index", as: :browse
  get "browse/categories", to: redirect("browse", status: 301)
  get "browse/:slug", to: "browse#show", as: :category, constraints: { slug: /collections|named-collections/ }
  get "browse/:kind/:slug", to: "collection_landings#show", as: :collection_landing,
                            constraints: { kind: /collections|named-collections/, slug: /[a-z0-9-]+/ }
  # Stories, themes and Discover sit under Browse (Dean, 26 Nov 2026): one Stories page holds the stories and the themes (after the
  # National Gallery of Art's Stories), each story and theme has its own page; the old addresses answer 301 with their query kept
  get "browse/stories", to: "stories#index", as: :stories
  get "browse/stories/:slug", to: "stories#show", as: :story, constraints: { slug: /[a-z0-9-]+/ }
  get "browse/themes", to: redirect("browse/stories#themes", status: 301), as: :themes
  get "browse/themes/:slug", to: "themes#show", as: :theme, constraints: { slug: /[a-z0-9-]+/ }
  get "browse/discover", to: "discover#index", as: :discover
  get "browse/discover/frame", to: "discover#frame", as: :discover_frame
  { "stories" => "browse/stories", "discover" => "browse/discover" }.each do |old, now|
    get old, to: redirect(status: 301) { |_params, request| [ "#{now}", request.query_string.presence ].compact.join("?") }, as: "legacy_#{old}"
  end
  get "themes", to: redirect("browse/stories#themes", status: 301), as: :legacy_themes
  get "stories/:slug", to: redirect(status: 301) { |params, request| [ "browse/stories/#{params[:slug]}", request.query_string.presence ].compact.join("?") },
                       as: :legacy_story, constraints: { slug: /[a-z0-9-]+/ }
  get "themes/:slug", to: redirect(status: 301) { |params, request| [ "browse/themes/#{params[:slug]}", request.query_string.presence ].compact.join("?") },
                      as: :legacy_theme, constraints: { slug: /[a-z0-9-]+/ }
  get "discover/frame", to: redirect("browse/discover/frame", status: 301), as: :legacy_discover_frame
  # Accessibility statement and privacy notice (CCS-148); placeholder wording until the University approves it
  get "accessibility", to: "pages#accessibility", as: :accessibility
  get "privacy", to: "pages#privacy", as: :privacy
  # The answer to the cookie notice (CCS-471): a POST only, so nothing here for a crawler to list
  post "cookie_notice", to: "cookie_notices#create", as: :cookie_notice

  # For crawlers (CCS-128, CCS-127): generated, so the environment's settings apply. The sitemap is an index of pages of up to 10,000 URLs.
  get "robots.txt", to: "seo#robots", format: false
  get "sitemap.xml", to: "seo#sitemap_index", format: false
  get "sitemaps/:page.xml", to: "seo#sitemap_page", as: :sitemap_page, constraints: { page: /\d+/ }, format: false
  get "llms.txt", to: "seo#llms", format: false

  # What the visitor sees for an error: Rails sends the failed request to /<status> (config.exceptions_app)
  %w[400 404 406 410 422 429 500 503].each { |code| match code, to: "errors#show", via: :all, defaults: { code: code }, as: "error_#{code}" }

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check
  # Liveness and readiness probes with a JSON answer (CCS-146): /healthz is the process only; /readyz also needs the database, Solr and the migrations.
  get "healthz" => "health#live", as: :liveness_check, format: false
  get "readyz" => "health#ready", as: :readiness_check, format: false

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"

  # De-bias notices: the page the record page's notice links to (DebiasTerms)
  get "language-in-our-records", to: "pages#language_in_records", as: :language_in_records

  # Galleries: a list its owner has shared by an unguessable link (CCS-61), so galleries and the share actions follow the saved records
  # setting with the lists. (Embeds and oEmbed were removed on 3 Dec 2026: no approved ticket.)
  constraints(->(_request) { Rails.configuration.x.saved_records }) do
    scope "galleries/:token", constraints: { token: /[A-Za-z0-9_-]{32}/ } do
      get "", to: "galleries#show", as: :gallery
      get "citations", to: "galleries#citations", as: :citations_gallery
      post "copy", to: "galleries#copy", as: :copy_gallery
    end
    scope "lists/:list_id", constraints: { list_id: /\d+/ } do
      post "share", to: "list_shares#create", as: :list_share
      post "share/regenerate", to: "list_shares#regenerate", as: :regenerate_list_share
      delete "share", to: "list_shares#destroy"
    end
  end
end
