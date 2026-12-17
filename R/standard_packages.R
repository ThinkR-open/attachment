# Standard packages that package code may call with `::` without declaring
# them.
#
# This mirrors R CMD check (`tools:::.check_packages_used()`): a `pkg::fun`
# call is accepted when `pkg` is one of the packages of priority "base", except
# methods and stats4, which must still be declared. So declaring utils, stats,
# graphics, grDevices, datasets, tools, ... for a `::` call is never needed.
#
# Declaring one is not harmless either. R CMD check counts an Imports entry as
# used only when the namespace is imported in NAMESPACE or called with `::`
# inside a function body. A call at the top level of a file, such as
# `utils::globalVariables(c("x"))` in R/globals.R, runs once at install time
# and leaves no trace in the installed package. A declared utils then raises
# "Namespace in Imports field not imported from: 'utils'". Since R 4.2.0 this
# NOTE also shows under --as-cran, hence under devtools::check().
standard_packages_usable_undeclared <- function() {
  setdiff(base_priority_packages(), c("base", "methods", "stats4"))
}

# The packages of priority "base". Never from installed.packages(): CRAN
# refuses it in package code, as it reads several files per installed package.
# Since R 4.4.0, `tools::standard_package_names()` gives the list. Before, the
# list is written here; it is the same from R 3.5 to 4.6. The export is
# fetched by name so that R CMD check on an older R does not report a missing
# object.
base_priority_packages <- function() {
  if ("standard_package_names" %in% getNamespaceExports("tools")) {
    standard_package_names <- getExportedValue("tools", "standard_package_names")
    return(standard_package_names()$base)
  }

  BASE_PRIORITY_BEFORE_R_4_4
}

BASE_PRIORITY_BEFORE_R_4_4 <- c(
  "base", "compiler", "datasets", "graphics", "grDevices", "grid",
  "methods", "parallel", "splines", "stats", "stats4", "tcltk", "tools",
  "utils"
)

# Removes from `pkgs` the standard packages that need no declaration, except
# those in `keep`. `keep` holds the packages imported in NAMESPACE: R refuses
# to install a package whose NAMESPACE imports a package that DESCRIPTION does
# not declare, so those must stay.
drop_undeclarable_standard <- function(pkgs, keep = NULL) {
  if (length(pkgs) == 0) {
    return(pkgs)
  }
  undeclared_ok <- setdiff(standard_packages_usable_undeclared(), keep)
  pkgs[!pkgs %in% undeclared_ok]
}

# Packages DESCRIPTION declares in Depends, R excluded. Empty when there is no
# DESCRIPTION yet or when it cannot be read.
declared_depends <- function(path.d) {
  if (!file.exists(path.d)) {
    return(character(0))
  }
  deps <- tryCatch(
    desc::desc_get_deps(file = path.d),
    error = function(e) {
      NULL
    }
  )
  if (is.null(deps)) {
    return(character(0))
  }

  setdiff(deps$package[deps$type == "Depends"], "R")
}
