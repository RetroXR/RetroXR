## KomgaArtCache: series and book covers for the Books tab's Komga list.
##
## KavitaArtCache's whole mechanism (disk, decode on the pool, textures a few a
## frame, retries) with Komga's answers: covers come from
## /api/v1/series/{id}/thumbnail and /api/v1/books/{id}/thumbnail, authorised by
## the X-API-Key header alone (Komga refuses the key in a query string), and are
## kept in user://komga_cache/<server+key>/covers/. Ids are Komga's strings.
class_name KomgaArtCache
extends KavitaArtCache


func _url_for(kind: String, id: Variant) -> String:
	var what := "series" if kind == "series" else "books"
	return "%s/api/v1/%s/%s/thumbnail" % [_config.base_url, what, str(id).uri_encode()]


func _covers_root() -> String:
	return KomgaConfig.CACHE_ROOT


func _server_name() -> String:
	return "Komga"
