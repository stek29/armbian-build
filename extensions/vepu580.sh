# SPDX-License-Identifier: GPL-2.0
# @description Build the optional Rockchip VEPU580 MPP encoder module.

function custom_kernel_config__v58_vepu580() {
	local revision=8498028270c13ff63724a1439714d0b73f7ebcd6
	local recipe_hash
	recipe_hash=$(sha256sum < "${EXTENSION_FILE}")
	kernel_config_modifying_hashes+=("v58_vepu580=${revision}-${recipe_hash%% *}")
	opts_m+=(VIDEO_ROCKCHIP_RKVENC)
	[[ -f .config ]] || return 0

	# Only the kernel configuration pass needs a checkout. Keep Armbian's
	# current directory and its kernel worktree settings outside this fetch.
	local cache_dir="${SRC}/cache/sources/rk3588-rkvenc/${revision}"
	(
		GIT_FIXED_WORKDIR="" GIT_BARE_REPO_FOR_WORKTREE="" GIT_EXPECTED_SHA1="${revision}" \
			fetch_from_repo "https://github.com/simonswine/rockchip-rk3588-rkvenc" \
			"rk3588-rkvenc" "commit:${revision}" yes
	)

	local media=drivers/media/platform/rockchip
	local driver="${media}/rkvenc-mpp"
	[[ -f ${media}/Kconfig && -f ${media}/Makefile ]] ||
		exit_with_error "vepu580" "missing Rockchip media Kconfig or Makefile in the kernel tree"
	mkdir -p "${driver}"
	git -C "${cache_dir}" archive "${revision}" -- Kconfig Kbuild 'rkvenc*.c' 'rkvenc*.h' |
		tar -xm -C "${driver}"
	sed -i 's/^obj-m += rkvenc.o$/obj-$(CONFIG_VIDEO_ROCKCHIP_RKVENC) += rkvenc.o/' "${driver}/Kbuild"

	local kconfig_entry="source \"${driver}/Kconfig\""
	local make_entry='obj-$(CONFIG_VIDEO_ROCKCHIP_RKVENC) += rkvenc-mpp/'
	grep -Fxq "${kconfig_entry}" "${media}/Kconfig" || printf '%s\n' "${kconfig_entry}" >> "${media}/Kconfig"
	grep -Fxq "${make_entry}" "${media}/Makefile" || printf '%s\n' "${make_entry}" >> "${media}/Makefile"

	# All boards sharing a kernel artifact must receive identical package contents.
	local rockchip_dts=arch/arm64/boot/dts/rockchip
	local overlay_dir="${rockchip_dts}/overlay"
	[[ -f ${rockchip_dts}/rk3588-h96-max-v58.dts && -f ${overlay_dir}/Makefile ]] || return 0
	local overlay=rockchip-rk3588-h96-max-v58-vepu580-core0
	git -C "${cache_dir}" show "${revision}:rk3588-rkvenc.dtso" |
		sed 's/"xunlong,orangepi-5-plus"/"haochuangyi,h96-max-v58"/' > "${overlay_dir}/${overlay}.dtso"
	local dt_entry="dtbo-\$(CONFIG_ARCH_ROCKCHIP) += ${overlay}.dtbo"
	grep -Fxq "${dt_entry}" "${overlay_dir}/Makefile" || printf '\n%s\n' "${dt_entry}" >> "${overlay_dir}/Makefile"
}
