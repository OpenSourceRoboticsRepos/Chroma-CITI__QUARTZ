#!/usr/bin/env python3
# coding: utf-8

import os
from datetime import datetime

def main():
    # Get CI ID from environment or use timestamp fallback
    ci_id = os.getenv("CI_PIPELINE_ID", datetime.now().strftime("%Y_%m_%d-%H_%M_%S"))
    logging_folder = f"run-{ci_id}"
    print(logging_folder)

if __name__ == "__main__":
    main()
