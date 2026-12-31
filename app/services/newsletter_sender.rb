class NewsletterSender
  Result = Struct.new(:sent, :failed, :remaining, keyword_init: true)

  def initialize(post)
    @post = post
  end

  def call
    raise ArgumentError, "post must be published" unless @post.published?

    seed_deliveries
    sent = 0
    failed = 0

    @post.newsletter_deliveries.where.not(status: :sent).includes(:subscriber).find_each do |delivery|
      begin
        NewsletterMailer.post_published(delivery.subscriber, @post).deliver_now
        delivery.update!(status: :sent, sent_at: Time.current, error: nil)
        sent += 1
      rescue StandardError => e
        delivery.update!(status: :failed, error: "#{e.class}: #{e.message}".truncate(500))
        failed += 1
      end
    end

    Result.new(sent: sent, failed: failed,
               remaining: @post.newsletter_deliveries.where.not(status: :sent).count)
  end

  private

  # Stamp newsletter_sent_at once; create one pending delivery per confirmed
  # subscriber that doesn't have one yet (the unique index makes this race-safe).
  def seed_deliveries
    @post.update!(newsletter_sent_at: Time.current) if @post.newsletter_sent_at.nil?
    Subscriber.confirmed.find_each do |subscriber|
      NewsletterDelivery.find_or_create_by!(post: @post, subscriber: subscriber)
    rescue ActiveRecord::RecordNotUnique
      nil
    end
  end
end
