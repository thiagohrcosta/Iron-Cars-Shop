# Capybara 3.40 clears the browser between tests with the origin "*", which
# Chrome 158+ rejects. Backport of https://github.com/teamcapybara/capybara/pull/2868:
# delete this file once a Capybara release includes it.
module CapybaraChromeReset
  def reset!
    origin = current_origin if @browser
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    execute_cdp("Network.clearBrowserCookies")
    execute_cdp("Storage.clearDataForOrigin", origin: origin, storageTypes: "local_storage") if origin && clear_all_storage?
  end

  private

  def current_origin
    current_url[%r{\Ahttps?://[^/]+}]
  rescue *unhandled_alert_errors
    nil # Capybara's own reset dismisses the alert
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeReset)
