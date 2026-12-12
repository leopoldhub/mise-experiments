-- Keep releases oldest first: mise uses this order when resolving latest.
return {
    digest = {
        description = "Hash a file using the company digest settings",
        releases = {
            { version = "1.1.0", sha256 = "18a30e2be8414a055a36c853d9ac0031fe140e53f81ba3bce23541d4350de86d" },
        },
    },
    uuid = {
        description = "Generate a version 4 UUID for test data",
        releases = {
            { version = "1.0.0", sha256 = "976cbf0d6f14baa908477c6d9506c49535ae60376b8d8a033e6a27bfdd1439f7" },
            { version = "1.1.0", sha256 = "bb444bf59f7eaadd6f80cd0cdd54087a1cfd44c4f731f14195be5b7044abde82" },
        },
    },
    verify = {
        description = "Verify a file against an expected digest",
        releases = {
            { version = "1.2.0", sha256 = "fcf6a385ad848d33be00049c556e8786cf47bad61811d81bbc4db8340d2257dd" },
        },
    },
}
