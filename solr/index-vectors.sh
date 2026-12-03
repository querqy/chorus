#!/bin/bash

source "$(dirname "$0")/../helpers.sh"
set -e

DATA_DIR="./solr/data"
if [ ! -f ./solr/data/finetuned-products-vectors-1.json ]; then
  echo -e "${MAJOR}Downloading the products-vectors-1.json.${RESET}"
  exe \
  curl -o ./solr/data/finetuned-products-vectors-1.json -k https://o19s-public-datasets.s3.amazonaws.com/chorus/product-finetuned-vectors-2023-06/finetuned-products-vectors-1.json
  verify_response "Downloading vector products batch 1"
fi
if [ ! -f ./solr/data/finetuned-products-vectors-2.json ]; then
  echo -e "${MAJOR}Downloading the products-vectors-2.json.${RESET}"
  exe \
  curl -o ./solr/data/finetuned-products-vectors-2.json -k https://o19s-public-datasets.s3.amazonaws.com/chorus/product-finetuned-vectors-2023-06/finetuned-products-vectors-2.json
  verify_response "Downloading vector products batch 2"
fi
if [ ! -f ./solr/data/finetuned-products-vectors-3.json ]; then
  echo -e "${MAJOR}Downloading the products-vectors-3.json.${RESET}"
  exe \
  curl -o ./solr/data/finetuned-products-vectors-3.json -k https://o19s-public-datasets.s3.amazonaws.com/chorus/product-finetuned-vectors-2023-06/finetuned-products-vectors-3.json
  verify_response "Downloading vector products batch 3"
fi
if [ ! -f ./solr/data/finetuned-products-vectors-4.json ]; then
  echo -e "${MAJOR}Downloading the products-vectors-4.json.${RESET}"
  exe \
  curl -o ./solr/data/finetuned-products-vectors-4.json -k https://o19s-public-datasets.s3.amazonaws.com/chorus/product-finetuned-vectors-2023-06/finetuned-products-vectors-4.json
  verify_response "Downloading vector products batch 4"
fi

cd "$DATA_DIR"
for f in finetuned-products-vectors*.json;
  do
    echo "Populating products from ${f}, please give it a few minutes!"
    exe \
    curl --user solr:SolrRocks 'http://localhost:8983/solr/ecommerce/update?commit=true' --data-binary @"$f" -H 'Content-type:application/json'
    verify_solr_response "Populating products from ${f}"
    sleep 5
   done;
