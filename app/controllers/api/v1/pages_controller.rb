class Api::V1::PagesController < ApplicationController
  before_action :authenticate_user!, only: [ :update ]
  before_action :set_page

  def show
    render json: page_json(@page)
  end

  def update
    # Two-tab staleness check, done UP FRONT against the value set_page loaded
    # (same strictly-behind contract as posts_controller#update: only a client
    # version behind the DB row is a genuine concurrent edit → 409).
    posted_lock = page_params[:lock_version]
    if posted_lock.present? && posted_lock.to_i < @page.lock_version
      return render json: { error: "This page has been modified in another tab. Please reload and try again." },
                    status: :conflict
    end

    if @page.update(page_params.except(:lock_version))
      render json: page_json(@page)
    else
      render json: { errors: @page.errors.full_messages }, status: :unprocessable_entity
    end
  rescue ActiveRecord::StaleObjectError
    render json: { error: "This page has been modified in another tab. Please reload and try again." },
           status: :conflict
  end

  private

  def set_page
    @page = Page.find_by!(slug: params[:slug])
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Page not found" }, status: :not_found
  end

  def page_params
    params.require(:page).permit(:title, :body, :lock_version)
  end

  def page_json(page)
    {
      id: page.id,
      slug: page.slug,
      title: page.title,
      body: page.body,
      lock_version: page.lock_version,
      updated_at: page.updated_at
    }
  end
end
