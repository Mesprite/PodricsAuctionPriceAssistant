Podric's Auction Price Assistant v0.1.1
WoW Forever / Auctionator v357

Installation: place PodricsAuctionPriceAssistant in Interface/AddOns and reload.
Auctionator must be enabled. No extra scans are initiated.

Requests: another player sends ?price followed by one shift-clicked item link
in guild chat or a whisper. Both request types receive a private whisper
back to the sender, because Forever can block automatic guild messages.
Own requests are ignored.
Example: ?price [Enchanted Leather]

/papa                  status and commands
/papa on or off        enable/disable all automatic replies
/papa guild on/off     enable/disable requests from guild chat
/papa whisper on/off   enable/disable requests from whispers
/papa test [item link] preview a reply locally without sending anything

Both request channels enabled by default. Any player who can whisper you can
request a price. No unsolicited messages; exact command and one item link
required. Rate limit: 2 seconds globally, 5 seconds per requester; requests
inside these windows are ignored, not queued. Install on one designated guild
responder if you want to avoid multiple replies from separate clients.

Price source: captures lowest positive unit buyout by base item ID from
Auctionator's completed full/whole-market incremental scan events. Snapshots
are saved per Auctionator market; ordinary item searches do not replace them.
The scan age refers to the captured snapshot, not a live market quote. Gear
variants are not distinguished, and are explicitly labelled as base-item prices.
No buyout in the last captured full scan is reported as such. Before the first
captured full scan, uses Auctionator's cached base-item quote with its day-level
age (or unknown age). A failed scan retains the previous snapshot. Prices are
rounded up to whole copper in captured scans. Extremely long item links are
replaced with the item ID to avoid sending broken hyperlinks.

Guild requests and private replies were confirmed in the live Forever client.
Direct whisper requests and full-scan capture still need live verification.
No remote services.
