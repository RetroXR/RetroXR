## Library — the services that fetch things for the player's library, kept
## outside the menu (the `Library` autoload).
##
## The RomM downloader and catalog, the core and firmware downloaders and the
## scrape queue were children of the spawn menu. The menu leaves the tree with
## the player on EVERY room change, and each of them stops its work when it
## leaves the tree: a 4 GB game half down was cancelled by walking through a
## door, a sync was dropped without a word, and the job it had on the Activity
## record stayed "running" for ever. A menu built again (another theme, a mod
## switched on) threw them away altogether. Mod downloads were moved out for the
## same reason (Modio, modio_service.gd).
##
## They live here, for the whole run, with the settings they share: one RomM
## config, one cache manifest, one scraper config, one gamelist manager. A menu
## TAKES them (SpawnMenu2D._init_*) and hears their signals; when it is freed
## its connections go with it, so it must connect METHODS, never lambdas.
##
## Built on first use (ensure), not at startup: BootScene may still be moving the
## data root, and these read their files from it.
class_name LibraryServices
extends Node

var romm_config: RommConfig = null
var romm_cache: RommCacheManifest = null
var romm_catalog: RommCatalog = null
var romm_downloader: RommDownloader = null
var core_downloads: CoreDownloadManager = null
var firmware: FirmwareInstaller = null
var scraper_config: ScraperConfig = null
var gamelists: GamelistManager = null
var scrape_queue: ScrapeQueue = null

var _built := false
var _restella: ReStellaService = null


## Make the services, the first time anything asks. Returns self, so a caller
## can write `Library.ensure().romm_downloader`.
func ensure() -> LibraryServices:
	if _built:
		return self
	_built = true
	var began := Time.get_ticks_msec()

	romm_config = RommConfig.new()
	romm_config.load_config()
	romm_cache = RommCacheManifest.new()
	romm_cache.load_manifest()

	romm_catalog = RommCatalog.new()
	romm_catalog.name = "RommCatalog"
	romm_catalog.setup(romm_config)
	add_child(romm_catalog)

	romm_downloader = RommDownloader.new()
	romm_downloader.name = "RommDownloader"
	romm_downloader.setup(romm_config, romm_cache)
	add_child(romm_downloader)

	core_downloads = CoreDownloadManager.new()
	core_downloads.name = "CoreDownloadManager"
	add_child(core_downloads)

	firmware = FirmwareInstaller.new()
	firmware.name = "FirmwareInstaller"
	add_child(firmware)

	scraper_config = ScraperConfig.new()
	scraper_config.load_config()
	gamelists = GamelistManager.new()
	# One queue for every scrape in the app. It owns the account's thread
	# allowance and one client per thread.
	scrape_queue = ScrapeQueue.new()
	scrape_queue.name = "ScrapeQueue"
	add_child(scrape_queue)
	scrape_queue.setup(scraper_config, gamelists)

	print("[Library] services made in %d ms: RomM catalog and downloader, core and firmware downloads, scrape queue"
		% (Time.get_ticks_msec() - began))
	return self


## Something is being fetched that quitting now would cut short.
## The reStella View client (ReStellaService): made the first time a Satellaview or a pamphlet asks, and kept for
## the run like the services above, so a room change never cancels a refresh. Separate from ensure(): it reads
## nothing until it is asked, and makes no request until a Satellaview tunes in.
func restella() -> ReStellaService:
	if _restella == null:
		_restella = ReStellaService.new()
		_restella.name = "ReStella"
		add_child(_restella)
	return _restella


func busy() -> bool:
	if not _built:
		return false
	return romm_downloader.is_busy() or core_downloads.is_busy() or firmware.is_busy() \
		or romm_catalog.is_syncing() or scrape_queue.is_busy()
