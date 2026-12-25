# Distributed under the terms of the GNU General Public License v2

EAPI=8

TOPOLOGY=2c2f735ae853e450ea50142435a6585c32711509
UCM=81c23071ff104ce3477e7ad1155be840d101d1b5

DESCRIPTION="DSP audio topology and sound card profile of the Retroid Pocket Nova"
HOMEPAGE="https://github.com/RetroidPocket/audioreach-topology https://github.com/RetroidPocket/alsa-ucm-conf"
SRC_URI="
	https://github.com/RetroidPocket/audioreach-topology/archive/${TOPOLOGY}.tar.gz -> ${P}-topology.tar.gz
	https://github.com/RetroidPocket/alsa-ucm-conf/archive/${UCM}.tar.gz -> ${P}-ucm.tar.gz
"
S="${WORKDIR}/audioreach-topology-${TOPOLOGY}"

LICENSE="BSD"
SLOT="0"
KEYWORDS="arm64"

RDEPEND="media-libs/alsa-ucm-conf"
BDEPEND="
	media-sound/alsa-utils
	sys-devel/m4
"

CARD=SM8550-RetroidPocket-I2S

src_compile() {
	m4 -I . ${CARD}.m4 >${CARD}.conf || die
	alsatplg -c ${CARD}.conf -o ${CARD}-tplg.bin || die
}

src_install() {
	insinto /lib/firmware/qcom/sm8550
	doins ${CARD}-tplg.bin

	cd "${WORKDIR}/alsa-ucm-conf-${UCM}/ucm2" || die
	insinto /usr/share/alsa/ucm2/RetroidPocket
	doins -r RetroidPocket/SM8550
	insinto /usr/share/alsa/ucm2/conf.d/sm8550
	doins conf.d/sm8550/${CARD}.conf
}
