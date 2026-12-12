-- Keep releases oldest first: mise uses this order when resolving latest.
return {
    digest = {
        description = "Hash a file using the company digest settings",
        releases = {
            { version = "1.1.0", sha256 = "18a30e2be8414a055a36c853d9ac0031fe140e53f81ba3bce23541d4350de86d" },
        },
    },
    verify = {
        description = "Verify a file against an expected digest",
        releases = {
            { version = "1.2.0", sha256 = "fcf6a385ad848d33be00049c556e8786cf47bad61811d81bbc4db8340d2257dd" },
        },
    },
}
