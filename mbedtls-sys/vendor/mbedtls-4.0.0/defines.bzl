# SPDX-FileCopyrightText: 2026 Copyright (c) Contributors to the Eclipse Foundation
#
# See the NOTICE file(s) distributed with this work for additional
# information regarding copyright ownership.
#
# This program and the accompanying materials are made available under the
# terms of the Apache License Version 2.0 which is available at
# https://www.apache.org/licenses/LICENSE-2.0
#
# SPDX-License-Identifier: Apache-2.0

# Same feature defines the Cargo build passes via CMAKE_C_FLAGS. They are
# applied as `local_defines` so they do not leak to dependents through CcInfo
# and silently change another mbedtls build in the same graph
# (MBEDTLS_THREADING_C changes struct layouts). Every C file that includes the
# mbedtls headers must use the same set; only the targets here and
# ed25519_psa_driver do.
MBEDTLS_DEFINES = [
    "MBEDTLS_SSL_RECORD_SIZE_LIMIT",
    "MBEDTLS_SSL_NULL_CIPHERSUITES",
    "MBEDTLS_ED25519_PSA_DRIVER",
    "MBEDTLS_THREADING_C",
    "MBEDTLS_THREADING_PTHREAD",
]
