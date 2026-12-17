# Standard packages that package code may call with `::` without declaring
# them, READ FROM THE RUNNING R rather than written down here.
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
  base_priority <- rownames(
    utils::installed.packages(lib.loc = .Library, priority = "base")
  )
  setdiff(base_priority, c("base", "methods", "stats4"))
}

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
