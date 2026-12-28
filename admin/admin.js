(function () {
    "use strict";
    var token = sessionStorage.getItem("drinkfornet-admin-token") || "";
    var $ = function (id) { return document.getElementById(id); };
    var error = $("error");

    function showError(message) { error.textContent = message || ""; }
    function api(action, data) {
        data = data || {};
        data.action = action;
        var isQuery = action === "status" || action === "vouchers";
        var body = Object.keys(data).map(function (key) {
            return encodeURIComponent(key) + "=" + encodeURIComponent(data[key]);
        }).join("&");
        var endpoint = "/cgi-bin/drinkfornet.lua" +
            (isQuery ? "?action=" + encodeURIComponent(action) : "");
        return fetch(endpoint, {
            method: isQuery ? "GET" : "POST",
            headers: { "X-DrinkForNet-Admin": token, "Content-Type": "application/x-www-form-urlencoded" },
            body: isQuery ? undefined : body
        }).then(function (response) {
            return response.json().catch(function () {
                throw new Error("Resposta inválida do servidor.");
            }).then(function (json) {
                if (!response.ok || json.ok === false) throw new Error(json.error || "Falha na requisição");
                return json;
            });
        });
    }
    function renderStatus(data) {
        var status = $("status");
        var rows = [
            ["Duração", data.duration + " segundos (25 minutos)"],
            ["Total", data.total],
            ["Disponíveis", data.available],
            ["Ativas", data.active],
            ["Expiradas", data.expired],
            ["Revogadas", data.revoked]
        ];
        status.textContent = "";
        rows.forEach(function (row) {
            var dt = document.createElement("dt");
            dt.textContent = row[0];
            var dd = document.createElement("dd");
            dd.textContent = String(row[1]);
            status.appendChild(dt);
            status.appendChild(dd);
        });
    }
    function loadStatus() {
        return api("status").then(renderStatus).catch(function (e) { showError(e.message); });
    }
    function loadVouchers() {
        return api("vouchers").then(function (data) {
            var tbody = $("vouchers");
            tbody.textContent = "";
            (Array.isArray(data.vouchers) ? data.vouchers : []).forEach(function (voucher) {
                var tr = document.createElement("tr");

                var idCell = document.createElement("td");
                idCell.textContent = voucher.id;

                var stateCell = document.createElement("td");
                stateCell.textContent = voucher.state;

                var expiresCell = document.createElement("td");
                expiresCell.textContent = voucher.expires
                    ? new Date(voucher.expires * 1000).toLocaleString("pt-BR")
                    : "—";

                var actionCell = document.createElement("td");
                if (voucher.state === "AVAILABLE" || voucher.state === "ACTIVE") {
                    var button = document.createElement("button");
                    button.type = "button";
                    button.dataset.id = voucher.id;
                    button.textContent = "Revogar";
                    button.addEventListener("click", function () {
                        if (!window.confirm("Revogar " + voucher.id + "?")) return;
                        api("revoke", { id: voucher.id }).then(loadVouchers).then(loadStatus)
                            .catch(function (e) { showError(e.message); });
                    });
                    actionCell.appendChild(button);
                }

                tr.appendChild(idCell);
                tr.appendChild(stateCell);
                tr.appendChild(expiresCell);
                tr.appendChild(actionCell);
                tbody.appendChild(tr);
            });
        }).catch(function (e) { showError(e.message); });
    }
    $("saveToken").addEventListener("click", function () {
        token = $("adminToken").value.trim();
        sessionStorage.setItem("drinkfornet-admin-token", token);
        $("authState").textContent = "Token salvo para esta sessão do navegador.";
        loadStatus();
        loadVouchers();
    });
    $("adminToken").value = token;
    $("refresh").addEventListener("click", function () { loadStatus(); });
    $("loadVouchers").addEventListener("click", function () { loadVouchers(); });
    $("generate").addEventListener("click", function () {
        showError("");
        api("generate", { count: $("count").value }).then(function (data) {
            var generated = Array.isArray(data.vouchers) ? data.vouchers : [];
            $("generated").textContent = generated.map(function (voucher) {
                return voucher.voucher || "";
            }).join("\n");
            $("copyGenerated").hidden = generated.length === 0;
            $("copyState").textContent = "";
            loadStatus();
            loadVouchers();
        }).catch(function (e) { showError(e.message); });
    });
    $("copyGenerated").addEventListener("click", function () {
        var text = $("generated").textContent;
        if (!text) return;
        if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).then(function () {
                $("copyState").textContent = "Códigos copiados.";
            }).catch(function () {
                $("copyState").textContent = "Não foi possível copiar. Selecione os códigos manualmente.";
            });
        } else {
            $("copyState").textContent = "Copie manualmente os códigos exibidos.";
        }
    });
    if (token) {
        loadStatus();
        loadVouchers();
    }
})();
