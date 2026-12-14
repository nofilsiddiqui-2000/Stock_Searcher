# Stock Searcher

A small, free, local-only stock watcher for Canadian retailers. It checks stores on a
schedule and alerts you the moment a product you want is **in stock, sold by the store
itself, and under your price limit**. It only alerts. It never buys anything.

It was built to catch a PS5 restock. It currently watches three consoles, each with its own
price limit:
- **PS5 Digital Edition**: every storage size (825GB and 1TB) and Digital bundles
- **PS5 with disc drive** ("Disc"): stores usually call it just "PlayStation 5 Slim 1TB Console"
- **PS5 Pro**

The parts are generic, so it can be
reused for other hard-to-find products; see [Reusing it](#reusing-it-for-other-products).

## What you get
- **Phone alert** through the free [ntfy](https://ntfy.sh) app, with a link straight to the product page.
- **Laptop alarm**: a loud looping sound and an always-on-top pop-up (Yes opens the product page).
- **One alert per restock**, not one every check. If the item sells out and comes back, you get another.
- **Status screen** in the terminal (`--status`, `--live`): last check per store, what was found,
  the last time each product was available, and the cheapest price it's in stock at right now
  (even over your limit or from a reseller), so you can see the going market price.
- **Stock history**: every restock and sell-out is added to `stock_history.csv`.
- **Fail-safe for blocked or broken stores**: a store that fails 3 times in a row is checked
  less often (after 15 min, then 30 min, then once an hour) so a temporary block can wear off,
  and goes back to normal on its first success. If it's still failing after an hour you get one
  phone warning, and another message when it works again. One store failing never stops the others.

## Stores
**Only online stock counts** (can be ordered for delivery). Stock sitting in a physical store
is ignored everywhere.

| Store | How it's checked | Every |
|---|---|---|
| Best Buy Canada | the site's own JSON search + availability API ("purchasable" for shipping); marketplace sellers ignored | 5 min |
| Canada Computers | PlayStation category page (site search as backup); its "Online" availability line | 5 min |
| Staples.ca | fixed product pages; must say "Delivery available". **One page per visit, in turns** | 20 min (each console's page about once an hour) |
| Walmart.ca | one search page for every model; only listings **sold by Walmart** | 20 min |
| Amazon.ca | search limited to **sold by Amazon.ca** | 20 min |
| EB Games | not supported: its bot check blocks automated browsers | – |

Staples, Walmart and Amazon block plain requests, so they are opened in a normal, visible
Microsoft Edge window (Playwright) for about a minute. **The watcher never tries to get
past a CAPTCHA or bot check**: if a store blocks it, that check just counts as failed and
is retried next time.

## Setup (Windows)
Needs Python 3.12+ and Microsoft Edge.

```powershell
pip install requests lxml pyyaml playwright
copy config.example.yaml config.yaml     # then edit config.yaml
python test_matcher.py                   # should print "all matcher tests passed"
python ps5_watch.py --test-alert         # phone notification + laptop alarm
powershell -ExecutionPolicy Bypass -File .\install_task.ps1
```

1. In `config.yaml`, set `ntfy.topic` to a long random name. Anyone who knows it can read
   your alerts.
2. On your phone, install **ntfy**, tap **+** and subscribe to that topic (server ntfy.sh).
   On Android, turn on **Instant delivery** for the topic and set the app's battery use to
   **Unrestricted**, or alerts only show up when you open the app.
3. `install_task.ps1` adds a Windows Task Scheduler task, "PS5 Stock Watch", that runs a check
   every 5 minutes **from 5 AM to 5 PM every day**, while you're logged in and the computer is
   awake. If it's asleep at 5 AM, checks start as soon as it wakes up and still stop at 5 PM.
   To change the hours, edit `$startAt` and `$hours` at the top of `install_task.ps1` and run
   it again, **and** change `CHECK_HOURS` near the top of the status section in `ps5_watch.py`
   to match (the script checks the clock itself, because Windows counts its hours from the
   first check that actually ran). Re-run `install_task.ps1` after moving the folder, too.

Optional shortcut: add this to your PowerShell profile (`notepad $PROFILE`) so `ps5` and
`ps5 --live` work from any terminal:
```powershell
function ps5 { python "C:\path\to\ps5_watch.py" --status @args }
```

## Commands
```powershell
python ps5_watch.py --status         # is it running, last check per store, what's in stock
python ps5_watch.py --status --live  # same, refreshing every 30 s (Ctrl+C to quit)
python ps5_watch.py --dry-run        # check every store now, print what was seen, no alerts
python ps5_watch.py --test-alert     # test the phone notification and the laptop alarm
python test_matcher.py               # run the tests
```
`status.cmd` opens the live status by double-click.

## Turning it off and on
Once installed, the watcher turns itself on at 5 AM and off at 5 PM every day (see Setup).
The status screen shows `OFF HOURS` outside those hours. To stop it completely, even during
those hours, run these in PowerShell (from Git Bash, wrap each one in `powershell -Command "..."`):

```powershell
# Turn it OFF (pause). Nothing is deleted; settings and history are kept.
Disable-ScheduledTask -TaskName "PS5 Stock Watch"

# Turn it back ON
Enable-ScheduledTask -TaskName "PS5 Stock Watch"

# Is it on or off? ("Ready" or "Running" = on, "Disabled" = off)
Get-ScheduledTask -TaskName "PS5 Stock Watch" | Select-Object State
```

- If a check is in progress when you turn it off, the task still shows `Running` until that
  check finishes (up to about 2 minutes, sometimes with an Edge window open). After that it
  shows `Disabled` and nothing more runs.
- `--status` still works while it's off. It says `NOT RUNNING - the scheduled task is disabled`
  and shows the results of the last check.
- Closing a `--status --live` window (or pressing Ctrl+C in it) does **not** stop the watcher.
  That window only shows results; the scheduled task does the checking.
- To remove it completely: `Unregister-ScheduledTask -TaskName "PS5 Stock Watch" -Confirm:$false`.
  To bring it back after that, run `install_task.ps1` again.

## Settings (`config.yaml`)
| Setting | What it does |
|---|---|
| `filters.max_price` | the products being watched (`PS5 Digital`, `PS5 Disc`, `PS5 Pro`), each with its price limit (before tax). Comment a line out to stop watching it. |
| `filters.min_price` | anything cheaper is treated as an accessory (stands, covers, fans), never alerted |
| `filters.first_party_only` | ignore marketplace / third-party sellers |
| `retailers` | turn each store on or off (`false`, or comment the line out) |
| `searches` | what each store searches for, per console (Staples: its product page links). Comment out any line. A store with no searches left for the watched consoles is skipped. Walmart should keep a single search (more get blocked). |
| `laptop_alarm` | play the alarm and show the pop-up on this computer |
| `browser_check_minutes` | how often the Edge-window stores are checked |
| `failure_alert_minutes` | how long a store can keep failing before you're warned (default 60) |

## Files
| File | |
|---|---|
| `ps5_watch.py` | everything: product matching, store checks, alerts, history, status screen |
| `test_matcher.py` | tests, using real listing titles and fake stores (no network) |
| `config.example.yaml` | settings template; your own copy is `config.yaml` (not in git) |
| `install_task.ps1` | installs the scheduled task |
| `status.cmd` | double-click live status |

Created while running (not in git): `state.json` (what's in stock, failures, history),
`ps5_watch.log`, `stock_history.csv`.

## How it works
Each run (`run_once` in `ps5_watch.py`):
1. Every enabled store returns a list of `Offer`s: title, price, URL, in stock or not,
   sold by the store or not, and a short stock note.
2. `product_of(title)` decides which product a listing is (or none). Each product has its own
   title matcher (`is_ps5_pro`, `is_ps5_digital`, `is_ps5_disc`) that excludes look-alikes such
   as refurbished/open-box units, other models and accessories (disc drives, SSDs "for PS5
   consoles", the PlayStation Portal, racing wheels).
3. `passes_filters` applies the price limits and the seller rule.
4. A listing that passes and is in stock, and wasn't on the previous run, triggers the alarm and
   the phone alert, and starts a history entry. When it's gone, the history entry is closed.
5. Stores that always list the product (sold out or not) must show at least one listing.
   Zero listings means the page changed, which counts as a failed check, not "sold out".

## Reusing it for other products
Everything product-specific is in `ps5_watch.py`, near the top of each section:

1. **Recognise the product**: write an `is_<product>(title)` matcher next to `is_ps5_pro`, add
   the name to `PRODUCTS`, and add it to `product_of`. Add real titles (including look-alikes
   that must *not* match) to `test_matcher.py`.
2. **Tell each store where to look**: add search words for it under `searches:` in `config.yaml`
   (Staples: product page URLs), also in `SEARCHES` in `ps5_watch.py` (the defaults used when
   config.yaml has no `searches:` section), and change `CC_PLAYSTATION_PAGE` (Canada Computers
   category page) if it's in another category.
3. **Set the price**: add `<product name>: <limit>` under `filters.max_price` in `config.yaml`, and
   adjust `min_price` so accessories stay out.
4. Run `python test_matcher.py` and `python ps5_watch.py --dry-run` and compare against the
   stores' websites before relying on it.

New store: write a `check_<store>(session_or_page, queries)` function that returns `Offer`s and
add it to `HTTP_RETAILERS` (plain requests) or `BROWSER_RETAILERS` (needs the Edge window).

## Things to know
- It only runs from 5 AM to 5 PM, and only while the computer is **on, awake and logged in**.
  No checks happen while it sleeps. Outside 5 AM-5 PM Windows may still start the task, but
  the script sees the time and quits straight away without checking anything.
- Stores change their pages. If a store shows **FAILED** on the status screen for a while, its
  page probably changed and its check function needs updating.
- Staples and Walmart show their bot check when one visit opens several pages, so Walmart
  runs a single search per visit and Staples opens one product page per visit, taking turns
  (Digital, Disc, Pro). Watching more products at Staples makes each page's turn come less often.
- Checking too often can get you blocked. Canada Computers once refused its search page to
  this connection after a few hours of 5-minute checks, which is why its category page is used
  (with the search as a backup) and why failing stores slow down by themselves.
- The status screen shows a slowed-down store as `FAILED (… slowed down, next try 12:28 AM)`.
- Times in the history are accurate to the check interval.
