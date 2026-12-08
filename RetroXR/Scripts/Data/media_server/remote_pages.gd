## RemotePages: which server a streamed book's path belongs to. A PDFBook whose
## pdf_path is `kavita://chapter/<id>` or `komga://book/<id>` reads its pages off
## that server (KavitaPages, KomgaPages); this is the one place that names both,
## so the book names neither.
##
## Both answer the same calls: open(host, path) -> "" or why not, page_total,
## page_size, cache_key(), fetch_page(host, page, to_path), server_name() and
## describe_error(res).
class_name RemotePages
extends RefCounted


static func is_remote(path: String) -> bool:
	return KavitaPages.is_remote(path) or KomgaPages.is_remote(path)


## A new reader for `path`'s server, or null for a path that is no server's.
static func for_path(path: String) -> RefCounted:
	if KavitaPages.is_remote(path):
		return KavitaPages.new()
	if KomgaPages.is_remote(path):
		return KomgaPages.new()
	return null
