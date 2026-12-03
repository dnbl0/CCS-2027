# frozen_string_literal: true

# /browse lists the ways in (the collections and named collections, CCS-19; the stories, themes and Discover, epic CCS-4), and each of its
# two pages lists every value of one (BrowseHubs) on the one template (browse/_template, browse/hub). The other ways in were removed on
# 3 Dec 2026: no approved Jira ticket (docs/removed-features-2027.md).
class BrowseController < ApplicationController
  layout "pages"

  # One Browse (docs/ia-audit-handover.md): the sections are CategoriesHelper::BROWSE_SECTIONS, each a category's values
  def index
    @browse_meta = Browse::Meta.index
  end

  def show
    @hub = BrowseHubs.find(params[:slug]) || raise(ActionController::RoutingError, "Not Found")
    @browse_meta = Browse::Meta.hub(@hub)
    @list = BrowseList.new(@hub, letter: params[:letter], filter: params[:filter], page: params[:page])
    return render("browse/unavailable", status: :service_unavailable) unless @list.available?

    # Every Browse page, after Google Arts & Culture's Places: "All", a mosaic of the values with pictures, or "A–Z", the whole list by letter
    @hub_view = params[:view] == "az" || @list.letter || @list.filter ? :az : :all
    @wall = @hub_view == :all ? Browse::Cards.wall(@hub) : []
    render "browse/hub"
  end
end
