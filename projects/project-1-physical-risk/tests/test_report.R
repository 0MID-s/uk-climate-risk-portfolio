library(testthat)

# The rendered page must work offline. Links that a reader can click are fine;
# anything a browser would load by itself from another server is not.
# The page is several megabytes, so it is searched as bytes, which is much faster.
page <- readChar("../report.html", file.size("../report.html"), useBytes = TRUE)

# Scripts and styles can also be packed into data URIs, so unpack those as well
packed <- regmatches(page, gregexpr("data:(text|application)/(css|javascript|x-javascript)[^\"')]*", page, useBytes = TRUE))[[1]]
unpack <- function(uri) {
  body <- sub("^[^,]*,", "", uri)
  if (grepl(";base64,", uri, fixed = TRUE)) rawToChar(jsonlite::base64_dec(body)) else curl::curl_unescape(body)
}
everything <- c(page, vapply(packed, unpack, character(1), USE.NAMES = FALSE))
found <- function(pattern) {
  hits <- regmatches(everything, gregexpr(pattern, everything, perl = TRUE, ignore.case = TRUE,
                                          useBytes = TRUE))
  iconv(substring(unlist(hits), 1, 200), "latin1", "UTF-8")
}

test_that("the page loads nothing from another server", {
  elsewhere <- "[\"']?\\s*(https?:)?//"
  expect_equal(found(paste0("<(script|img|iframe|source|video|audio|embed|object)\\b[^>]*\\s(src|data|srcset)\\s*=\\s*", elsewhere, "[^>]*")), character(0))
  expect_equal(found(paste0("<link\\b[^>]*\\shref\\s*=\\s*", elsewhere, "[^>]*")), character(0))
  expect_equal(found(paste0("url\\(", elsewhere, "[^)]*")), character(0))
  expect_equal(found("@import[^;]*https?://[^;]*"), character(0))
  # Quarto ships an accessibility checker that would load axe-core, but it runs
  # only if the page has this element. The report does not switch it on.
  expect_equal(found("id=[\"']?quarto-axe-checker-options"), character(0))
  calls <- found("(fetch|importScripts|import)\\(\\s*[\"']https?://[^)]*")
  expect_equal(calls[!grepl("/pin/axe-core@", calls, fixed = TRUE)], character(0))
})

test_that("the map draws its own land and uses no tile server", {
  expect_equal(found("\"method\":\"add(Provider|WMS)?Tiles\""), character(0))
  expect_equal(found("https?://[^\"' ]*\\{z\\}[^\"' ]*"), character(0))
  widgets <- regmatches(page, gregexpr("(?s)<script type=\"application/json\" data-for=[^>]*>.*?</script>",
                                       page, perl = TRUE, useBytes = TRUE))[[1]]
  map <- widgets[grepl("addCircleMarkers", widgets, fixed = TRUE, useBytes = TRUE)]
  expect_length(map, 1)
  Encoding(map) <- "UTF-8"
  calls <- jsonlite::fromJSON(gsub("^<script[^>]*>|</script>$", "", map), simplifyVector = FALSE)$x$calls
  drawn <- function(method) length(Filter(function(call) call$method == method, calls)[[1]]$args[[1]])
  outline <- jsonlite::fromJSON("../data/land_outline.geojson", simplifyVector = FALSE)
  expect_gt(length(outline$features), 3)
  expect_equal(drawn("addPolygons"), length(outline$features))
  expect_equal(drawn("addCircleMarkers"), 50)
  expect_gt(length(found("Contains OS data")), 0)
})
