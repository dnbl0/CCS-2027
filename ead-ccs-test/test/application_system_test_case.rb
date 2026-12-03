require "test_helper"
require "capybara/cuprite"

# System tests drive a real headless Chrome over the DevTools protocol (Cuprite). Set BROWSER_PATH to use a Chrome or
# Chromium that is not on the PATH. They search the Solr core at SOLR_URL, which must hold the indexed records
# (see docs/solr-dev.md).
class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Capybara waits this long for a page to change before an assertion fails. The 2 s default is too short when the machine
  # or the CI runner is busy: a Turbo page change (view switch, a link to /bookmarks) has failed assertions that pass on rerun.
  Capybara.default_max_wait_time = 6

  driven_by :cuprite, screen_size: [ 1440, 900 ], options: { browser_options: { "no-sandbox" => nil }, process_timeout: 30, timeout: 15 }

  # The cookie notice (CCS-471) is at the top of every page for a visitor who has not answered it; most tests are not about it, so
  # each starts as a visitor who has. test/system/cookie_notice_test.rb starts without the cookie.
  setup { page.driver.set_cookie(CookieNotice::COOKIE.to_s, CookieNotice.value("acknowledged")) }

  # axe-core comes from the static site's dependencies (npm install at the repository root)
  AXE = Rails.root.join("../node_modules/axe-core/axe.min.js")
  AXE_TAGS = %w[wcag2a wcag2aa wcag21a wcag21aa].freeze
  WCAG22_TAGS = %w[wcag22aa best-practice].freeze

  # Waits for a condition instead of for a fixed time (audit T15): a fixed sleep is too short on a busy runner and wasted time
  # on a quiet one. Polls the block every 50 ms and fails with `what` if it is still false after `timeout` seconds.
  # `what` may be a lambda, read only on failure (to say what was still pending).
  def wait_until(what, timeout: Capybara.default_max_wait_time)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
    until yield
      flunk "Timed out after #{timeout}s waiting for #{what.respond_to?(:call) ? what.call : what}" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
      sleep 0.05
    end
  end

  # Every finite CSS transition and animation on the page (tooltip fades, slide-outs, chevron turns) has finished. Endless
  # ones (a loading spinner) are ignored, or this would never return.
  def wait_for_animations
    wait_until(-> { "animations to finish (still running: #{running_animations.join(', ')})" }) { running_animations.empty? }
  end

  # The finite animations and transitions still moving something: name and element. An endless one (a spinner) never finishes; one
  # still waiting out its delay has not started; and a picture's six-second "show it anyway" (image-reveal-late,
  # components/image_reveal.css) only fades in a picture that never loaded: none of them moves the page.
  def running_animations
    page.evaluate_script(<<~JS)
      document.getAnimations().filter(function (a) {
        var timing = a.effect.getComputedTiming();
        return a.playState === "running" && timing.endTime !== Infinity && timing.progress !== null && a.animationName !== "image-reveal-late";
      }).map(function (a) {
        var el = a.effect.target;
        return (a.animationName || a.transitionProperty) + " on " + (el ? (el.id ? "#" + el.id : el.tagName.toLowerCase() + "." + String(el.className).split(" ")[0]) : "?");
      })
    JS
  end

  # The page has settled: no request in flight, no animation running, and two frames painted since, so a layout that was going
  # to change has changed. For a test that proves something does NOT happen (the page does not move, nothing is announced).
  def wait_for_settled_page
    page.driver.wait_for_network_idle
    wait_for_animations
    page.evaluate_async_script("var done = arguments[0]; requestAnimationFrame(function () { requestAnimationFrame(done) })")
  end

  # A value read by the block has stopped changing between two reads 100 ms apart (a smooth scroll or a zoom has ended)
  def wait_until_stable(what)
    last = Object.new
    wait_until("#{what} to stop changing") do
      now = yield
      stable = now == last
      last = now
      sleep 0.1 unless stable
      stable
    end
  end

  # Fails with each violation (rule, impact, elements) when axe finds any on the current page. `except` lists rule ids
  # that are known and tracked elsewhere; `tags` are the axe rule sets (AXE_TAGS + WCAG22_TAGS also checks WCAG 2.2 AA).
  # within: a CSS selector to check only that part of the page (an open menu panel), else the whole document
  def assert_accessible(except: [], tags: AXE_TAGS, within: nil)
    flunk "axe-core is not installed: run npm install at the repository root" unless AXE.exist?

    page.execute_script(AXE.read) unless page.evaluate_script("typeof axe") == "object"
    violations = page.evaluate_async_script(<<~JS, tags, within)
      var tags = arguments[0], within = arguments[1], done = arguments[arguments.length - 1];
      axe.run(within ? { include: [ within ] } : document, { runOnly: { type: "tag", values: tags } }).then(function (results) {
        done(results.violations.map(function (v) {
          return { id: v.id, impact: v.impact, help: v.help, targets: v.nodes.slice(0, 3).map(function (n) { return n.target.join(" ") }) };
        }));
      });
    JS
    violations = violations.reject { |violation| except.include?(violation["id"]) }

    assert_empty violations, violations.map { |v| "#{v["id"]} (#{v["impact"]}): #{v["help"]} at #{v["targets"].join(" | ")}" }.join("\n")
  end
end
