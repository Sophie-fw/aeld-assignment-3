#!/bin/bash
# Script outline to install and build kernel.
# Author: Siddhant Jajoo.

set -e
set -u

OUTDIR=/tmp/aeld
KERNEL_REPO=git://git.kernel.org/pub/scm/linux/kernel/git/stable/linux-stable.git
KERNEL_VERSION=v5.15.163
BUSYBOX_VERSION=1_33_1
FINDER_APP_DIR=$(realpath $(dirname $0))
ARCH=arm64
CROSS_COMPILE=aarch64-none-linux-gnu-
CROSS_COMPILE_DIR=aarch64-none-linux-gnu

if [ $# -lt 1 ]
then
	echo "Using default directory ${OUTDIR} for output"
else
	OUTDIR=$1
	echo "Using passed directory ${OUTDIR} for output"
fi

mkdir -p ${OUTDIR}

cd "$OUTDIR"
if [ ! -d "${OUTDIR}/linux-stable" ]; then
    #Clone only if the repository does not exist.
	echo "CLONING GIT LINUX STABLE VERSION ${KERNEL_VERSION} IN ${OUTDIR}"
	git clone ${KERNEL_REPO} --depth 1 --single-branch --branch ${KERNEL_VERSION}
fi
if [ ! -e ${OUTDIR}/linux-stable/arch/${ARCH}/boot/Image ]; then
    cd linux-stable
    echo "Checking out version ${KERNEL_VERSION}"
    git checkout ${KERNEL_VERSION}

    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} mrproper #Clean command
    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} defconfig
    make -j4 ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} all
    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} modules
    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} dtbs

fi

echo "Adding the Image in outdir"

cp ${OUTDIR}/linux-stable/arch/${ARCH}/boot/Image ${OUTDIR}/

echo "Creating the staging directory for the root filesystem"
cd "$OUTDIR"
if [ -d "${OUTDIR}/rootfs" ]
then
	echo "Deleting rootfs directory at ${OUTDIR}/rootfs and starting over"
    sudo rm  -rf ${OUTDIR}/rootfs
fi

### Creation of Base Directories
mkdir ./rootfs
cd ./rootfs
mkdir ./bin
mkdir ./dev
mkdir ./etc
mkdir ./lib
mkdir ./lib64
mkdir ./proc
mkdir ./sys
mkdir ./tmp
mkdir ./sbin
mkdir ./home

mkdir ./usr
mkdir ./usr/bin
mkdir ./usr/sbin

mkdir ./var

cd "$OUTDIR"
if [ ! -d "${OUTDIR}/busybox" ]
then
git clone https://github.com/mirror/busybox.git
    cd busybox
    git checkout ${BUSYBOX_VERSION}

    make distclean
    make defconfig

else
    cd busybox
fi

make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE}
make CONFIG_PREFIX="${OUTDIR}/rootfs" ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} install

cd ${OUTDIR}/rootfs

echo "Library dependencies"
INTERPRETER=$(${CROSS_COMPILE}readelf -a bin/busybox | grep "program interpreter")
echo "${INTERPRETER}"
REGEX="\/lib\/(.+)\]"
if [[ $INTERPRETER =~ $REGEX ]]
then
  interpreter_LOC=$(find / -name "${BASH_REMATCH[1]}" -print -quit 2>/dev/null)
  cp "${interpreter_LOC}" ./lib/
fi

SHARED_LIB=$(${CROSS_COMPILE}readelf -a bin/busybox | grep "Shared library")
echo "${SHARED_LIB}"
REGEX="\[(.+)\]"
for var in ${SHARED_LIB}
do
  if [[ $var =~ $REGEX ]]
  then
      FILE_LOC=$(find / -name "${BASH_REMATCH[1]}" -print -quit 2>/dev/null)
      cp "${FILE_LOC}" ./lib/
  fi
done

cp /usr/${CROSS_COMPILE_DIR}/lib/libm.so.6 ./lib/
cp /usr/${CROSS_COMPILE_DIR}/lib/libresolv.so.2 ./lib/
cp /usr/${CROSS_COMPILE_DIR}/lib/libc.so.6 ./lib/


mknod -m 666 ${OUTDIR}/rootfs/dev/null c 1 3
mknod -m 666 ${OUTDIR}/rootfs/dev/console c 5 1

cd "${FINDER_APP_DIR}"
make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} clean
make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} all

cp finder-test.sh ${OUTDIR}/rootfs/home
cp autorun-qemu.sh ${OUTDIR}/rootfs/home
cp finder.sh ${OUTDIR}/rootfs/home
cp writer ${OUTDIR}/rootfs/home
mkdir ${OUTDIR}/rootfs/home/conf
cp -a ./conf/. ${OUTDIR}/rootfs/home/conf


chown -R root:root ${OUTDIR}/rootfs

cd ${OUTDIR}/rootfs
#find . -print0 | cpio --null -o -H newc --owner root:root | gzip > /tmp/aeld/initramfs.cpio.gz

find . | cpio -H newc -ov --owner root:root > ${OUTDIR}/initramfs.cpio
gzip -f ${OUTDIR}/initramfs.cpio
