#!/bin/bash

source "$(dirname "$0")/../helpers.sh"
set -e

DATA_DIR="./solr/data"
for i in 1 2 3 4; do
  f="finetuned-products-vectors-${i}.json"
  if [ ! -f "$DATA_DIR/$f" ]; then
    echo -e "${MAJOR}Downloading the products-vectors-${i}.json.${RESET}"
    exe \
    curl -o "$DATA_DIR/$f" -k "https://o19s-public-datasets.s3.amazonaws.com/chorus/product-finetuned-vectors-2023-06/$f"
    verify_response "Downloading vector products batch ${i}"
  fi
done

cd "$DATA_DIR"
for f in finetuned-products-vectors*.json;
  do
    echo "Populating products from ${f}, please give it a few minutes!"
    exe \
    curl --user solr:SolrRocks 'http://localhost:8983/solr/ecommerce/update?commit=true' --data-binary @"$f" -H 'Content-type:application/json'
    verify_solr_response "Populating products from ${f}"
    sleep 5
   done;
