# A STANDARD PACKAGE CALLED WITH `::` IS NOT DECLARED IN IMPORTS.
#
# R CMD check accepts `utils::fun` without any declaration, and counts a
# declared Imports entry as used only when it is imported in NAMESPACE or
# called inside a function body. `utils::globalVariables()` at the top level of
# R/globals.R is neither, so declaring utils for it raised "Namespace in
# Imports field not imported from: 'utils'".

copy_dummy_standard <- function() {
  tmpdir <- tempfile("dummystandard")
  dir.create(tmpdir)
  file.copy(
    system.file("dummypackage", package = "attachment"), tmpdir, recursive = TRUE
  )

  return(file.path(tmpdir, "dummypackage"))
}

amend_quietly <- function(path) {
  suppressMessages(suppressWarnings(att_amend_desc(
    path = path,
    document = FALSE,
    must.exist = FALSE,
    check_if_suggests_is_installed = FALSE,
    use.config = FALSE
  )))
}

deps_of <- function(path, type) {
  deps <- desc::desc_get_deps(file.path(path, "DESCRIPTION"))

  return(deps$package[deps$type == type])
}

write_r <- function(path, file, lines) {
  writeLines(lines, con = file.path(path, "R", file))
}

test_that("utils::globalVariables() at top level does not declare utils", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  write_r(dummypackage, file = "globals.R", lines = 'utils::globalVariables(c("x"))')
  amend_quietly(dummypackage)

  expect_false("utils" %in% deps_of(dummypackage, type = "Imports"))
  # the example in the dummy package calls library(utils): Suggests keeps
  # its previous behaviour and does not gain utils because R/ uses it
  expect_false("utils" %in% deps_of(dummypackage, type = "Suggests"))
})

test_that("a utils declared by an earlier run is removed", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  write_r(dummypackage, file = "globals.R", lines = 'utils::globalVariables(c("x"))')
  d <- desc::desc(file = file.path(dummypackage, "DESCRIPTION"))
  d$set_dep("utils", type = "Imports")
  d$write()

  amend_quietly(dummypackage)

  expect_false("utils" %in% deps_of(dummypackage, type = "Imports"))
})

test_that("a standard package called with :: inside a function is not declared", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  write_r(
    dummypackage,
    file = "tools_use.R",
    lines = c("f <- function(x) {", "  tools::file_ext(x)", "}")
  )
  amend_quietly(dummypackage)

  expect_false("tools" %in% deps_of(dummypackage, type = "Imports"))
})

test_that("a standard package imported in NAMESPACE stays declared", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  # the dummy NAMESPACE carries importFrom(stats,na.omit), and R/ also calls
  # stats::na.omit(): stats must stay, or the package no longer installs
  amend_quietly(dummypackage)
  expect_true("stats" %in% deps_of(dummypackage, type = "Imports"))

  cat("importFrom(utils,head)\n", file = file.path(dummypackage, "NAMESPACE"), append = TRUE)
  write_r(dummypackage, file = "globals.R", lines = 'utils::globalVariables(c("x"))')
  amend_quietly(dummypackage)
  expect_true("utils" %in% deps_of(dummypackage, type = "Imports"))
})

test_that("methods and stats4 still need a declaration", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  write_r(
    dummypackage,
    file = "s4.R",
    lines = c("f <- function() {", '  methods::new("numeric")', "}")
  )
  amend_quietly(dummypackage)

  expect_true("methods" %in% deps_of(dummypackage, type = "Imports"))
})

test_that("a non-standard package used at top level is still declared", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  write_r(dummypackage, file = "top.R", lines = 'glue::glue("x")')
  amend_quietly(dummypackage)

  expect_true("glue" %in% deps_of(dummypackage, type = "Imports"))
})

test_that("the standard set is read from the running R", {
  std <- standard_packages_usable_undeclared()

  expect_true(all(c("utils", "stats", "tools", "graphics") %in% std))
  expect_false(any(c("base", "methods", "stats4") %in% std))
  expect_identical(drop_undeclarable_standard(character(0)), character(0))
  expect_identical(
    drop_undeclarable_standard(c("utils", "glue", "stats"), keep = "stats"),
    c("glue", "stats")
  )
})

test_that("the list written for R < 4.4 is the one R gives", {
  skip_if_not(
    "standard_package_names" %in% getNamespaceExports("tools"),
    "tools::standard_package_names() needs R >= 4.4.0"
  )
  standard_package_names <- getExportedValue("tools", "standard_package_names")

  expect_setequal(BASE_PRIORITY_BEFORE_R_4_4, standard_package_names()$base)
})

test_that("package code never calls installed.packages()", {
  # CRAN refused attachment 0.3.0 for it (2022-09-15): it reads several
  # files per installed package
  # the sources sit two levels up when the tests run from the source tree;
  # R CMD check runs them from a copy without R/, hence the skip
  r_files <- list.files(
    testthat::test_path("..", "..", "R"),
    pattern = "[.][Rr]$",
    full.names = TRUE
  )
  skip_if(length(r_files) == 0, "R/ sources not available")

  code <- unlist(lapply(r_files, readLines))
  code <- code[!grepl("^\\s*#", code)]

  expect_gt(length(code), 100)
  expect_false(any(grepl("installed[.]packages\\(", code)))
})

test_that("a quoted NAMESPACE import keeps the package declared", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  cat('importFrom("utils", head)\n', file = file.path(dummypackage, "NAMESPACE"), append = TRUE)
  write_r(dummypackage, file = "globals.R", lines = 'utils::globalVariables(c("x"))')
  amend_quietly(dummypackage)

  expect_true("utils" %in% deps_of(dummypackage, type = "Imports"))
})

test_that("att_from_namespace() reads every import directive as R does", {
  ns <- tempfile("NAMESPACE")
  on.exit(unlink(ns), add = TRUE)
  writeLines(c(
    "export(f)",
    'importFrom("utils", head)',
    "importFrom( stats , median )",
    "import(glue, magrittr)",
    "importClassesFrom(methods, representation)",
    "importMethodsFrom(Matrix, show)"
  ), con = ns)

  expect_setequal(
    att_from_namespace(ns, document = FALSE),
    c("utils", "stats", "glue", "magrittr", "methods", "Matrix")
  )
})

test_that("a standard package declared in Depends stays in Depends", {
  dummypackage <- copy_dummy_standard()
  on.exit(unlink(dirname(dummypackage), recursive = TRUE), add = TRUE)

  d <- desc::desc(file = file.path(dummypackage, "DESCRIPTION"))
  d$set_dep("grid", type = "Depends")
  d$write()
  # the scan sees grid::, not the unqualified call: only Depends makes
  # grid.rect() reachable, so grid must not be dropped
  write_r(
    dummypackage,
    file = "grid_use.R",
    lines = c("f <- function() {", "  grid::grid.newpage()", "  grid.rect()", "}")
  )
  amend_quietly(dummypackage)

  expect_true("grid" %in% deps_of(dummypackage, type = "Depends"))
})
