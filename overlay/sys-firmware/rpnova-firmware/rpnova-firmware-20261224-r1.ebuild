# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="Firmware for the Retroid Pocket Nova"
HOMEPAGE="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git"

LINUX_FIRMWARE="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/@?h=20261124"
ROCKNIX="https://raw.githubusercontent.com/ROCKNIX/extra-firmware/8703322be52ab3ff8639d5ba593a202b31d089a2/SM8550/@"
ARMADA="https://raw.githubusercontent.com/armada-os/armada/f76cd9dff17f6511448a36e336ea9a9fd850f2ef/@"
VENDOR="https://raw.githubusercontent.com/TheMuppets/proprietary_vendor_retroidpocket_RPN/2dc36e5990fc98b613d5014fc6f210457770f969/proprietary/vendor/firmware/@"

# Download address, path below /lib/firmware
FILES=(
	# GPU
	"${LINUX_FIRMWARE/@/qcom/a740_sqe.fw}" qcom/a740_sqe.fw
	"${LINUX_FIRMWARE/@/qcom/gmu_gen70200.bin}" qcom/gmu_gen70200.bin
	"${LINUX_FIRMWARE/@/qcom/sm8550/a740_zap.mbn}" qcom/sm8550/retroidpocket/a740_zap.mbn
	# Video decoder
	"${ROCKNIX/@/qcom/vpu/vpu30_p4.mbn}" qcom/vpu/vpu30_p4.mbn
	# Audio and sensor DSP: the vendor's split image, joined into one file
	"${ARMADA/@/system_files/usr/lib/firmware/qcom/sm8550/retroidpocket/rpnova/adsp.mbn}" qcom/sm8550/retroidpocket/rpnova/adsp.mbn
	"${ARMADA/@/system_files/usr/lib/firmware/qcom/sm8550/retroidpocket/rpnova/adsp_dtb.mbn}" qcom/sm8550/retroidpocket/rpnova/adsp_dtb.mbn
	# Sensor settings from the vendor's system, valid only with this DSP firmware
	"${ARMADA/@/packages/armada-ssc/data/retroid-pocket-nova.tar.gz}" qcom/sm8550/retroidpocket/rpnova/sensors.tar.gz
	# Compute DSP
	"${ROCKNIX/@/qcom/sm8550/ayn/cdsp.mbn}" qcom/sm8550/retroidpocket/cdsp.mbn
	"${ROCKNIX/@/qcom/sm8550/ayn/cdsp_dtb.mbn}" qcom/sm8550/retroidpocket/cdsp_dtb.mbn
	# Speaker amplifiers
	"${VENDOR/@/aw883xx_acf.bin}" qcom/sm8550/retroidpocket/rpnova/aw883xx_acf.bin
	# Wi-Fi: firmware and board data belong together
	"${ROCKNIX/@/ath12k/WCN7850/hw2.0/amss.bin}" ath12k/WCN7850/hw2.0/amss.bin
	"${ROCKNIX/@/ath12k/WCN7850/hw2.0/board-2.bin}" ath12k/WCN7850/hw2.0/board-2.bin
	"${ROCKNIX/@/ath12k/WCN7850/hw2.0/m3.bin}" ath12k/WCN7850/hw2.0/m3.bin
	"${ROCKNIX/@/ath12k/WCN7850/hw2.0/regdb.bin}" ath12k/WCN7850/hw2.0/regdb.bin
	# Bluetooth
	"${LINUX_FIRMWARE/@/qca/hmtbtfw20.tlv}" qca/hmtbtfw20.tlv
	"${LINUX_FIRMWARE/@/qca/hmtnv20.bin}" qca/hmtnv20.bin
	"${LINUX_FIRMWARE/@/qca/hmtnv20.b10f}" qca/hmtnv20.b10f
	"${LINUX_FIRMWARE/@/qca/hmtnv20.b112}" qca/hmtnv20.b112
	"${LINUX_FIRMWARE/@/qca/hmtnv20.b201}" qca/hmtnv20.b201
	"${LINUX_FIRMWARE/@/qca/hmtnv20.b202}" qca/hmtnv20.b202
)
for ((i = 0; i < ${#FILES[@]}; i += 2)); do
	SRC_URI+=" ${FILES[i]} -> ${P}-${FILES[i + 1]//\//-}"
done
unset i

S="${WORKDIR}"
LICENSE="linux-fw-redistributable all-rights-reserved"
SLOT="0"
KEYWORDS="arm64"
RESTRICT="bindist mirror strip"
QA_PREBUILT="*"

src_unpack() { :; }

src_install() {
	local i
	for ((i = 1; i < ${#FILES[@]}; i += 2)); do
		insinto "/lib/firmware/${FILES[i]%/*}"
		newins "${DISTDIR}/${P}-${FILES[i]//\//-}" "${FILES[i]##*/}"
	done
}
