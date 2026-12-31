class NewsletterMailer < ApplicationMailer
  def confirm_subscription(subscriber)
    @subscriber = subscriber
    @confirm_url = "#{site_url}/api/v1/subscriptions/confirm?token=#{subscriber.confirmation_token}"
    mail(to: subscriber.email, subject: "Confirm your subscription to ryanriegel.com")
  end

  def post_published(subscriber, post)
    @subscriber = subscriber
    @post = post
    @site_url = site_url
    @post_url = "#{site_url}/articles/#{post.slug}"
    @unsubscribe_url = "#{site_url}/subscribe/unsubscribe?token=#{subscriber.unsubscribe_token}"
    @unsubscribe_api_url = "#{site_url}/api/v1/subscriptions/unsubscribe?token=#{subscriber.unsubscribe_token}"
    @cover_url = cover_url_for(post)
    @excerpt = excerpt_for(post)

    headers["List-Unsubscribe"] = "<#{@unsubscribe_api_url}>"
    headers["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"

    mail(to: subscriber.email, subject: post.title) do |format|
      format.html
      format.text
    end
  end

  private

  def site_url
    ENV.fetch("SITE_URL", "https://ryanriegel.com").chomp("/")
  end

  def cover_url_for(post)
    return nil unless post.cover_image.attached?

    host = ENV.fetch("ASSET_HOST", site_url)
    Rails.application.routes.url_helpers.rails_blob_url(post.cover_image.blob, host: host)
  end

  def excerpt_for(post)
    post.excerpt.presence ||
      ActionView::Base.full_sanitizer.sanitize(post.body.to_s).squish.truncate(200)
  end
end
