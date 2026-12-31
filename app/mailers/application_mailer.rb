class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("NEWSLETTER_FROM", "Ryan Riegel <newsletter@ryanriegel.com>")
  layout "mailer"
end
