@echo Updating sky maps...
@python scripts/astrophotography-visualization.py --populate-coords --astap-path "C:\Program Files\astap\astap.exe"
@python scripts/astrophotography-visualization.py --generate-map --min-focal-length 0 --max-focal-length 300 --output-file skymap-short.png
@python scripts/astrophotography-visualization.py --generate-map --min-focal-length 300 --max-focal-length 1000 --output-file skymap-medium.png
@python scripts/astrophotography-visualization.py --generate-map --min-focal-length 1000 --max-focal-length 10000 --output-file skymap-long.png
@python scripts/astrophotography-visualization.py --generate-map --min-focal-length 0 --max-focal-length 10000 --output-file skymap-all.png

@pause
