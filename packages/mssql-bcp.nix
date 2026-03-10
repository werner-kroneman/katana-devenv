{ lib
, stdenv
, fetchurl
, dpkg
, patchelf
, unixODBC
, makeWrapper
, unixODBCDrivers
}:

stdenv.mkDerivation rec {
  pname = "mssql-bcp";
  version = "18.2.1.1-1";

  src = fetchurl {
    url = "https://packages.microsoft.com/debian/11/prod/pool/main/m/mssql-tools18/mssql-tools18_${version}_amd64.deb";
    sha256 = "70f219b0d7a4d4a9ff3596164a9018bf5bbc61d4313c83186010f81b3f292218";
  };

  nativeBuildInputs = [ dpkg patchelf makeWrapper ];

  unpackPhase = ''
    dpkg -x $src ./
  '';

  installPhase = ''
    mkdir -p $out/bin $out/etc
    cp opt/mssql-tools18/bin/bcp $out/bin/bcp
    cp -r opt/mssql-tools18/share $out/

    cat > $out/etc/odbcinst.ini <<EOF
[ODBC Driver 18 for SQL Server]
Description=Microsoft ODBC Driver 18 for SQL Server
Driver=${unixODBCDrivers.msodbcsql18}/lib/libmsodbcsql-18.1.so.1.1
UsageCount=1
EOF
  '';

  postFixup = ''
    patchelf --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" $out/bin/bcp
    patchelf --set-rpath ${lib.makeLibraryPath [ unixODBC stdenv.cc.cc ]} $out/bin/bcp

    wrapProgram $out/bin/bcp \
      --set ODBCSYSINI "$out/etc"
  '';

  meta = with lib; {
    description = "Microsoft SQL Server command-line tool bcp";
    license = licenses.unfree;
    platforms = [ "x86_64-linux" ];
  };
}
