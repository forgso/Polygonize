#!/bin/bash
function help { echo "usage: "`basename $0`" [options] <rasterfile>"
                echo "Erzeugt eine Outline von Rasterdaten als Polygon Shape File"
                echo "Options:"
                echo "-h, --help                help"
                echo "-b, --A_band[=n]          Kanal wählen (default = 1)"
                echo "-m, --mag                 Magnetik Daten"
                echo "-r, --rad                 Radar Daten"
                echo "-a, --area[=x]            Mindestfläche der zu löschenden Löcher in m^2 (default = 0)"
                echo "example: "`basename $0`" -b 1 raster.tif"
                echo "example: "`basename $0`" --A_band=1 raster.tif"
                echo "version: 11.09.2025"
                exit; }


[[ $1 == "" ]] && { help; }


A_band=4
mag=0
rad=0
area=0

#get options
TEMP=`getopt -o hb:rm --long help,A_band:,rad,mag \
     -n 'outline' -- "$@"`

if [ $? != 0 ] ; then echo "Terminating.." >&2 ; exit 1 ; fi

# Note the quotes around `$TEMP': they are essential!
eval set -- "$TEMP"

while true; do
    case "$1" in
        -h|--help) help ;;
        -m|--mag) mag=1; shift ;;
        -r|--rad) rad=1; shift ;;
        -b|--A_band)
            declare -i A_band=$2
            shift 2 ;;
        -a|--area) area=$2; shift 2 ;;
        --) shift; break ;;
        *) echo "Internal error!"; exit 1 ;;
    esac
done

a="$1"
base=$(basename "${a%.*}")
dir=$(dirname "$a")


echo ${a::-4}
echo $base



if [ $mag -eq 1 ] ; then
    gdal_calc.py -A $a --outfile=tmp.tif --calc="A<1.70141000000000007e+38"
    gdal_polygonize.py tmp.tif -b 1 -f "ESRI Shapefile" "$dir/$base.shp" "$base" DN -overwrite
    rm tmp.tif
fi

if [ $rad -eq 1 ]; then
    [ -e "$dir/$base.dbf" ] && rm "$dir/$base.dbf"
    [ -e "$dir/$base.shp" ] && rm "$dir/$base.shp"
    [ -e "$dir/$base.shx" ] && rm "$dir/$base.shx"
#     rm -f "$dir/$base.dbf" "$dir/$base.shp" "$dir/$base.shx"
    gdal_calc.py -A $a --A_band=$A_band --outfile=tmp.tif --calc="A>0"
    gdal_polygonize.py -b 1 tmp.tif "$dir/$base.shp"
    ogrinfo "$dir/$base.shp" -dialect SQLite -sql "delete from $base where DN=0"
    rm tmp.tif
fi

# echo "Lösche Löcher kleiner als $area m^2..."

# layer_noholes="${base}_noholes"

# layer_noholes="${base}_noholes"
layer_noholes="${base}"


# python3 remove_holes.py "$dir/$base.shp" "$dir/$layer_noholes" --area "$area"


# ogr2ogr -f "ESRI Shapefile" "$dir/${base}_noholes.shp" "$dir/$base.shp" -dialect sqlite -sql "SELECT ST_RemoveHoles(geometry, $area) AS geometry, * FROM '$base'"
#
# layer_noholes="${base}_noholes"
# ogr2ogr -f "ESRI Shapefile" \
#   "$dir/${layer_noholes}.shp" \
#   "$dir/$base.shp" \
#   -dialect sqlite \
#   -sql "
#     SELECT
#       BuildPolygon(ST_ExteriorRing(geometry)) AS geometry,
#       *
#     FROM '$base'
#     WHERE geometry IS NOT NULL
#   "
#



ogrinfo "$dir/${layer_noholes}.shp"  -sql  "ALTER TABLE $layer_noholes add column flaeche real(10,3)"
ogrinfo -dialect sqlite "$dir/${layer_noholes}.shp"  -sql "UPDATE $layer_noholes SET flaeche = ST_Area(geometry)"

echo "Fertig! Ergebnis: $dir/${base}_noholes.shp"



